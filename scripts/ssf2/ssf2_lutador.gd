extends RefCounted
## Lutador do SSF2: porte do Character do motor (data/run, desmontado por tools/ssf2/avm2.py) — estados
## (CState), a linha do tempo de cada animação (sub-rótulos e scripts de quadro da stance, gravados por
## tools/ssf2/luta_scripts.py), corrida, pulos, queda, plataformas atravessáveis e borda, na mesma ordem
## do Character.PERFORMALL. Unidades do SSF2: px por passo, y para baixo, 30 passos por segundo.
## Constantes: stats do lutador (getOwnStats), padrões do CharacterData e timers/literais do Character
## (motor.json "personagem"). Cada função portada cita Classe.metodo.

const SSF2Motor := preload("res://scripts/ssf2/ssf2_motor.gd")
const SSF2Palco := preload("res://scripts/ssf2/ssf2_palco.gd")
const SSF2Golpes := preload("res://scripts/ssf2/ssf2_golpes.gd")

# especiais do estagiário: a lógica segue a linha do tempo do Mario no golpe equivalente (o b_forward dele é o
# golpe na corrida do Mario, Task 4)
const ESPECIAL_DO_MARIO := {"b": "b", "b_up": "b_up", "b_down": "b_down", "b_forward": "a_forward"}
# métodos do próprio personagem que os scripts registram como ouvintes (SSF2Character)
const METODOS_DO_PERSONAGEM := ["toHelpless", "toHeavyLand", "toLand", "toIdle", "endAttack", "jumpToContinue", "dodgeLand"]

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
	LEDGE_CLIMB: "subindo", LEDGE_ROLL: "rolando_borda", DISABLED: "indefeso", ATTACKING: "golpe", SHIELDING: "escudo",
	SHIELD_DROP: "escudo", INJURED: "atingido", FLYING: "voando", TUMBLE_FALL: "caindo", CRASH_LAND: "no_chao",
	CRASH_GETUP: "levantando", DEAD: "morto", REVIVAL: "renascendo", ENTRANCE: "entrada", DIZZY: "atordoado",
	DODGE_ROLL: "rolando", ROLL: "rolando", SIDESTEP_DODGE: "esquiva", AIR_DODGE: "esquiva_ar", GRABBING: "agarrando",
	CAUGHT: "agarrado", TECH_GROUND: "tecnica", TECH_ROLL: "tecnica", STUNNED: "atordoado"}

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
# o índice de superfícies do palco (SSF2Palco: *_num, *_inicio, *_lista, faixas de x), guardado aqui porque o chão é
# testado centenas de vezes por passo
var _plat_num := PackedFloat64Array()
var _plat_ini := PackedInt32Array()
var _plat_lista := PackedInt32Array()
var _sol_num := PackedFloat64Array()
var _sol_ini := PackedInt32Array()
var _sol_lista := PackedInt32Array()
var _baldes_x0 := 0.0
var _baldes_n := 0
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
var brilho := 0.0  # setBrightness do m_checkInvincible (0–100: offset de cor brilho × 2,55)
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
var _jab_guardado := false  # J apertado durante o jab, vale quando ele passa do quadro ativo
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

# golpes (Character.Attack / m_charAttack / performAttackChecks) e acertos (takeDamage / handleHit)
var golpe_atual := ""  # m_attack.Frame
var ja_acertou := {}  # índice da vítima → AttackID com que já a acertou
var carga := 0  # m_attack.ChargeTime
var _atk := {}  # m_attack (AttackState)
var _box_override := {}  # updateAttackBoxStats: número da caixa → campos
var _ids_recebidos: Array = []  # stackAttackID: instâncias de golpe que já acertaram este lutador
var _stale_ids: Array = []  # staleIDArray
var _uid := 0  # Utils.getUID
var _smash_timer := 0
var _attack_delay := 0
var _buffer := {}  # m_pressedControlsBuffer: o último aperto feito num estado que guarda comandos
var _landing_lag = null  # SSF2CharacterExt.setLandingLag: true → "continue", false → toLand
var _congelado := false  # m_actionShot
var _force_tumble_fall := false
var _forced_crash := false
var _tumbled_crash := false
var _can_bounce := false
var _has_bounced := false
var _rng := RandomNumberGenerator.new()

# defesa (Task 8): escudo, esquivas, agarrões, borda e levantar
var escudo_hp := 100.0  # m_shieldPower (Character.<init>)
var agarrado_por: RefCounted = null  # quem segura este lutador (CAUGHT)
var agarrando: RefCounted = null  # quem este lutador segura (m_grabbed)
var _grab_timer := 0.0
var _pummel_timer := 0.0
var _shield_timer := 0
var _shield_delay := 0
var _roll_timer := 0
var _current_roll_speed := 0.0
var _dizzy_timer := 0.0
var _dizzy_shield := false
var _tech_ready := false
var _can_tech := true
var _tech_let_go := true

# KO e renascer (Task 10): Character.killCharacter / loseLife / m_checkRevival
var visivel := true
var _ponto_renascer := Vector2.ZERO
var _respawn_t := 0
var _brilho_inv := 25  # m_invincibleBrightness
var _brilho_sobe := true  # m_invincibleUp
var _revival_t := 0

# scripts: createTimer / addEventListener (Task 9)
var _timers_script: Array = []  # {"nome", "intervalo", "restante", "conta", "pausa"}
var _ouvintes := {}  # tipo do evento → [nomes]


func _init(d: Dictionary, p: RefCounted, i: int, f: int) -> void:
	dados = d
	palco = p
	_plat_num = p.plataformas_num
	_plat_ini = p.plataformas_inicio
	_plat_lista = p.plataformas_lista
	_sol_num = p.solidos_num
	_sol_ini = p.solidos_inicio
	_sol_lista = p.solidos_lista
	_baldes_x0 = p.baldes_x0
	_baldes_n = p.baldes_n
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
	_rng.seed = 7919 + indice
	_finish("m_hitLagLandDelay")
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
	if cs == DEAD or cs == REVIVAL:
		_passo_fora_da_luta(entrada)
		_m_check_invincible()
		_atualizar_publicos()
		return
	_preperform()
	_ler_controles(entrada)
	_rodar_timers()
	_check_frame_control()
	_check_timers()
	_check_hit_lag()
	_m_check_invincible()
	_m_check_dizzy()
	_m_check_teching()
	_m_forces()
	_m_ground_collision_test()
	_m_char_shield()
	_m_char_grab()
	_m_char_jump()
	_m_char_attack()
	_m_char_roll()
	_m_char_hang()
	_m_char_crouch()
	_m_char_run()
	_m_char_fall()
	_m_flip_direction()
	_check_frame_control()
	_check_hit_stun()
	_frames_no_estado += 1
	_atualizar_publicos()


func _atualizar_publicos() -> void:
	estado = String(NOMES.get(cs, "estado_%d" % cs))
	if cs == ATTACKING:
		if golpe_atual.begins_with("throw_"):
			estado = "arremessando"
		elif golpe_atual == "ledge_attack":
			estado = "ataque_borda"
	carga = int(_atk.get("carga", 0))
	pulos_ar = maxi(0, int(stats.get("max_jump", 1)) - _jump_count)


# Character.m_getKey: teclas seguradas e apertadas neste passo
func _ler_controles(e: Dictionary) -> void:
	var x := int(e.get("x", 0))
	var y := int(e.get("y", 0))
	_held_antes = _held.duplicate()
	# no SSF2 o BUTTON2 é o golpe normal e o BUTTON1 o especial (Character.m_charAttack, m_charCrouch)
	_held = {"LEFT": x < 0, "RIGHT": x > 0, "UP": y < 0, "DOWN": y > 0, "JUMP": bool(e.get("pulo", false)),
		"BUTTON2": bool(e.get("ataque", false)) or bool(e.get("ataque_p", false)),
		"BUTTON1": bool(e.get("especial", false)) or bool(e.get("especial_p", false)),
		"SHIELD": bool(e.get("escudo", false)), "GRAB": bool(e.get("agarrar_p", false))}
	for k in _held:
		_pressed[k] = bool(_held[k]) and not bool(_held_antes.get(k, false))
	_pressed["BUTTON2"] = _pressed["BUTTON2"] or bool(e.get("ataque_p", false))
	_pressed["BUTTON1"] = _pressed["BUTTON1"] or bool(e.get("especial_p", false))
	_pressed["GRAB"] = bool(e.get("agarrar_p", false))
	_pressed["LEFT"] = _pressed["LEFT"] or (x < 0 and bool(e.get("x_toque", false)))
	_pressed["RIGHT"] = _pressed["RIGHT"] or (x > 0 and bool(e.get("x_toque", false)))
	_pressed["UP"] = _pressed["UP"] or (y < 0 and bool(e.get("y_toque", false)))
	_pressed["DOWN"] = _pressed["DOWN"] or (y > 0 and bool(e.get("y_toque", false)))
	_pressed["JUMP"] = _pressed["JUMP"] or bool(e.get("pulo_p", false))
	_pressed["SHIELD"] = _pressed["SHIELD"] or bool(e.get("escudo_p", false))
	if bool(e.get("smash", false)):
		_smash_timer = 0
	# Character.processControlsBuffer: o que foi apertado num estado que guarda comandos vale quando ele acaba
	var apertou := false
	for k in ["BUTTON1", "BUTTON2", "JUMP", "SHIELD", "GRAB"]:
		apertou = apertou or bool(_pressed[k])
	if _guarda_comandos(cs):
		if apertou:
			_buffer = _pressed.duplicate()
	elif not _buffer.is_empty():
		_soltar_buffer()


func _pulo_apertado() -> bool:  # Character.jumpIsPressed
	return bool(_pressed["JUMP"])


func _pulo_segurado() -> bool:  # Character.jumpIsHeld
	return bool(_held["JUMP"])


# --- estados ------------------------------------------------------------------------------------

func _hitstun_ou_paralisia() -> bool:  # InteractiveSprite.isHitStunOrParalysis: congelado no impacto
	return _congelado


func _guarda_comandos(estado_: int) -> bool:  # Character.isBufferableState
	return estado_ in [LAND, JUMP_CHAMBER, LEDGE_ROLL, LEDGE_CLIMB, TECH_GROUND, TECH_ROLL] \
		or (estado_ == ATTACKING and not bool(_atk.get("iasa", false)))


func _soltar_buffer() -> void:
	for k in _buffer:
		if bool(_buffer[k]):
			_pressed[k] = true
	_buffer = {}


func _livre(permite: Array = []) -> bool:  # Character.inFreeState
	return not (cs in OCUPADOS) or cs in permite


func _is_landing() -> bool:  # Character.isLanding
	return cs == LAND or cs == HEAVY_LAND


func _landing_skidding_chambering() -> bool:  # Character.isLandingOrSkiddingOrChambering
	return _is_landing() or cs == SKID or cs == JUMP_CHAMBER


func _in_knockback() -> bool:  # InteractiveSprite.inKnockback
	return vel_kb.x != 0.0 or vel_kb.y != 0.0


func _prevent_fall_off_state() -> bool:  # Character.inPreventFallOffState
	return (cs == ATTACKING and not bool(_atk.get("can_fall_off", true))) \
		or cs in [GRABBING, SHIELDING, SHIELD_DROP, TECH_ROLL, DODGE_ROLL, CRASH_GETUP, ROLL, SIDESTEP_DODGE, LEDGE_ROLL]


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
	if mudou and not _ouvintes.is_empty():
		_disparar("STATE_CHANGE")
	if mudou and cs != ATTACKING and cs != ITEM_TOSS:
		_timers_script.clear()  # flushTimers / removeAllTempEvents
		_ouvintes.clear()
	if _guarda_comandos(antes) and not _guarda_comandos(cs) and not _buffer.is_empty():
		_soltar_buffer()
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
		ATTACKING:
			_tocar(golpe_atual, true)
		INJURED:
			_tocar("hurt")
		FLYING:
			_tocar("flying" if _tem_rotulo("flying") else "hurt")
		CRASH_LAND, CRASH_GETUP:
			_tocar("crash")
		REVIVAL:
			_tocar("revival" if _tem_rotulo("revival") else "stand")
		DEAD:
			_tocar("fall")
		SHIELDING, SHIELD_DROP:
			_tocar("defend")
		DIZZY:
			_tocar("dizzy" if no_chao else "falling")
		DODGE_ROLL:
			_tocar("dodgeroll")
		SIDESTEP_DODGE:
			_tocar("sidestep")
		AIR_DODGE:
			_tocar("airdodge")
		ROLL:
			_tocar("roll" if _tem_rotulo("roll") else "dodgeroll")
		TECH_GROUND:
			_tocar("tech_ground" if _tem_rotulo("tech_ground") else "getup")
		TECH_ROLL:
			_tocar("tech_roll" if _tem_rotulo("tech_roll") else "dodgeroll")
		GRABBING:
			_tocar("grab")
		CAUGHT:
			_tocar("hurt")
		_:
			pass


# Character.forceEndAttack (m_safeToEndAttack trava a reentrada: o ouvinte de CHAR_ATTACK_COMPLETE pode chamá-lo)
var _seguro_para_terminar := true


func _force_end_attack() -> void:
	if not _seguro_para_terminar:
		return
	_seguro_para_terminar = false
	_force_end_attack_dentro()
	_seguro_para_terminar = true


func _force_end_attack_dentro() -> void:
	var antes := cs
	var alvo := IDLE
	if cs == SHIELDING or cs == SHIELD_DROP or cs == DODGE_ROLL or cs == SIDESTEP_DODGE:
		intangivel = 0
	if cs == ATTACKING:
		if not no_chao:
			alvo = JUMP_FALLING
		_attack_delay = int(_atk.get("attack_delay", 0))
		golpe_atual = ""
		_landing_lag = null
		if not _ouvintes.is_empty():
			_disparar("CHAR_ATTACK_COMPLETE")
			if cs != antes:
				return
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


func _linha_do_mario(rotulo: String) -> bool:
	if not a_tem_golpes():
		return false
	var a: Dictionary = (dados.get("animacoes", {}) as Dictionary).get(rotulo, {})
	if ESPECIAL_DO_MARIO.has(rotulo):
		return true
	return a.has("linha_mario") and not (rotulo in ROTULOS_DE_GOLPE) and not (dados.get("golpes", {}) as Dictionary).has(rotulo)


func a_tem_golpes() -> bool:
	return not (dados.get("golpes", {}) as Dictionary).is_empty()


func _linha_de(rotulo: String) -> Dictionary:
	var anims: Dictionary = dados.get("animacoes", {})
	var a: Dictionary = anims.get(rotulo, {})
	if a_tem_golpes() and ESPECIAL_DO_MARIO.has(rotulo):
		var fonte: Dictionary = anims.get(String(ESPECIAL_DO_MARIO[rotulo]), {})
		if fonte.has("linha_mario"):
			return fonte["linha_mario"]
	if _linha_do_mario(rotulo) and a.has("linha_mario"):
		return a["linha_mario"]
	if a.has("scripts"):
		return a
	return {"quadros": int(a.get("quadros", 1)), "rotulos": {}, "scripts": {}}


# o golpe acaba por script (endAttack, toHelpless…)? Se não (golpes do estagiário), acaba no último quadro
func _linha_tem_fim() -> bool:
	if _linha.has("_tem_fim"):
		return bool(_linha["_tem_fim"])
	var tem := false
	for cmds in (_linha.get("scripts", {}) as Dictionary).values():
		for c in cmds:
			if String(c[0]) in ["endAttack", "toHelpless", "toHeavyLand", "toIdle", "toLand"]:
				tem = true
	_linha["_tem_fim"] = tem
	return tem


# Character.playFrame: troca de rótulo (a stance nova começa no primeiro quadro)
func _tocar(rotulo: String, recomecar: bool = false) -> void:
	if anim == rotulo and not recomecar:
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
	if cs == ATTACKING:
		if _carregando_sem_rotulo():
			return
		if quadro >= n - 1 and not _linha_tem_fim():
			_end_attack()
			return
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
	var linha := _linha
	var rotulo := anim
	if SSF2Golpes.substitui_quadro(self, q):
		return
	SSF2Golpes.quadro(self, q)
	var cmds = (_linha.get("scripts", {}) as Dictionary).get(str(q))
	if cmds != null:
		_rodar_comandos(cmds, prof, linha, rotulo)
	if rotulo == anim and is_same(linha, _linha):
		SSF2Golpes.depois_do_quadro(self, q)


func _rodar_comandos(cmds: Array, prof: int, linha: Dictionary, rotulo: String) -> void:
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
		"addEffectToList":
			# DonkeyKongExt/PikachuExt/IchigoExt.addEffectToList: guarda o efeito para tirar depois; aqui o efeito do
			# argumento (attachEffect) sai do mesmo jeito e some sozinho no fim da animação dele
			var a = c[1] if c.size() > 1 else null
			if a is Array and (a as Array).size() > 2 and String(a[0]) == "call" and String(a[1]) == "attachEffect" \
					and a[2] is String:
				_efeito_do_script(String(a[2]), a[3] if (a as Array).size() > 3 and a[3] is Dictionary else {})
		"removeChargeEffect", "clearEffectsOnStateChange", "removeAllEffects", "stopSound", "print":
			pass  # os efeitos e sons da cena tocam uma vez e somem sozinhos: não há o que tirar
		"setAttackEnabled":
			# Character.setAttackEnabled desliga o golpe até um ReenableTimer; o Skull Bash desliga b_forward/b_up sem
			# timer (o Pikachu religa por código dele): no estagiário isso tiraria a recuperação para sempre
			pass
		"set":
			if c.size() > 2:
				_vars_clipe[String(c[1])] = c[2]
		"setGlobalVariable":
			if c.size() > 2:
				_globais[String(c[1])] = c[2]
		"resetJumps":
			_jump_count = 0
		"playAttackSound":
			if c.size() > 1:
				_som_do_golpe("attackSound%d_id" % int(_num(c[1])), "som")
		"playVoiceSound":
			if c.size() > 1:
				_som_do_golpe("attackVoice%d_id" % int(_num(c[1])), "voz")
		"updateAttackBoxStats":
			# o objeto vem literal ou de uma variável do clipe (ex.: jabFinishStats do jab do Meta Knight)
			var stats = (c[2] if c[2] is Dictionary else _resolver(c[2])) if c.size() > 2 else null
			if stats is Dictionary:
				var n := int(_num(c[1]))
				var o: Dictionary = _box_override.get(n, {})
				for k in stats:
					var v = _resolver(stats[k])
					if v is bool or v is String or v is float or v is int:
						o[k] = v
				_box_override[n] = o
		"updateAttackStats":
			if c.size() > 1 and c[1] is Dictionary:
				_atualizar_golpe(c[1])
		"refreshAttackID":
			if cs == ATTACKING:
				_atk["id"] = _novo_uid()
		"setLandingLag":
			if c.size() > 1:
				_set_landing_lag(bool(c[1]))
		"toHelpless":
			_force_end_attack()
			if not no_chao:
				_set_state(DISABLED)
		"toHeavyLand":
			_force_end_attack()
			_set_state(HEAVY_LAND)
		"setIntangibility":
			intangivel = -1 if (c.size() > 1 and bool(c[1])) else 0
		"resetMovement":
			vel = Vector2.ZERO
		"setXSpeed":
			# InteractiveSprite.setXSpeed(v, absoluto = true): relativo ao lado para onde olha quando falso
			var v := _num(_resolver(c[1])) if c.size() > 1 else 0.0
			var absoluto := bool(c[2]) if c.size() > 2 and c[2] is bool else true
			vel.x = v if absoluto else v * face
		"setYSpeed":
			var vy := _num(_resolver(c[1])) if c.size() > 1 else 0.0
			vel.y = vy
			if vy < 0.0 and no_chao:
				_unattach_from_ground()
		"se":
			if c.size() > 3:
				_rodar_comandos(c[2] if _condicao(c[1]) else c[3], prof, _linha, anim)
		"createTimer":
			if c.size() > 3:
				var nome_t := _nome_de(c[3])
				if nome_t != "":
					parar_timer(nome_t)
					var opcoes: Dictionary = c[4] if c.size() > 4 and c[4] is Dictionary else {}
					_timers_script.append({"nome": nome_t, "intervalo": maxi(1, int(_num(c[1]))), "restante": int(_num(c[2])),
						"conta": 0, "pausa": bool(opcoes.get("pauseHitstun", false))})
		"destroyTimer":
			if c.size() > 1:
				parar_timer(_nome_de(c[1]))
		"addEventListener":
			if c.size() > 2:
				var tipo := _nome_de(c[1])
				var nome_o := _nome_de(c[2])
				if tipo != "" and nome_o != "":
					var lista: Array = _ouvintes.get(tipo, [])
					if not lista.has(nome_o):
						lista.append(nome_o)
					_ouvintes[tipo] = lista
		"removeEventListener":
			if c.size() > 2:
				(_ouvintes.get(_nome_de(c[1]), []) as Array).erase(_nome_de(c[2]))
		"fireProjectile":
			if c.size() > 1 and c[1] is String:
				disparar_projetil(String(c[1]), _num(_resolver(c[2])) if c.size() > 2 else 0.0, _num(_resolver(c[3])) if c.size() > 3 else 0.0)
		"flip":
			face = -face
		"unnattachFromGround":
			_unattach_from_ground()
		"toIdle":
			_force_end_attack()
			_set_state(IDLE)
		"toLand":
			_force_end_attack()
			_set_state(LAND)
			vel.y = 0.0
		_:
			pass  # especiais e agarrões: Tasks 8–9


func _num(v) -> float:
	return float(v) if v is float or v is int else 0.0


# ["get", nome] → variável do clipe (ou global do personagem); ["call", "flipX", n] → n para o lado que olha
func _resolver(v):
	if v is Array and (v as Array).size() >= 2 and String(v[0]) == "get":
		var nome := String(v[1])
		if _vars_clipe.has(nome):
			return _vars_clipe[nome]
		return _globais.get(nome)
	if v is Array and (v as Array).size() >= 3 and String(v[0]) == "call" and String(v[1]) == "flipX" and v[2] != null:
		return float(v[2]) * face
	return v


func _nome_de(v) -> String:
	if v is Array and (v as Array).size() >= 2 and String(v[0]) == "get":
		return String(v[1])
	return String(v) if v is String else ""


func _condicao(c) -> bool:  # ["call", "isOnGround"], ["call", "getGlobalVariable", nome], ["nao", …]
	if not (c is Array) or (c as Array).is_empty():
		return false
	match String(c[0]):
		"nao":
			return not _condicao(c[1])
		"call":
			match String(c[1]):
				"isOnGround":
					return no_chao
				"inAir":
					return not no_chao
				"isFacingRight":
					return face > 0
				"getGlobalVariable":
					return bool(_globais.get(String(c[2]), false)) if c.size() > 2 else false
	return false


# --- timers e ouvintes dos scripts (SSF2API.createTimer / addEventListener) -------------------------------------

func _rodar_timers() -> void:
	if _timers_script.is_empty():
		return
	for t in _timers_script.duplicate():
		if not _timers_script.has(t):
			continue
		if bool(t["pausa"]) and _hitstun_ou_paralisia():
			continue
		t["conta"] = int(t["conta"]) + 1
		if int(t["conta"]) % int(t["intervalo"]) != 0:
			continue
		_rodar_rotina(String(t["nome"]))
		if int(t["restante"]) > 0:
			t["restante"] = int(t["restante"]) - 1
			if int(t["restante"]) == 0:
				_timers_script.erase(t)


func parar_timer(nome: String) -> void:
	for t in _timers_script.duplicate():
		if String(t["nome"]) == nome:
			_timers_script.erase(t)


func _disparar(tipo: String) -> void:
	for nome in (_ouvintes.get(tipo, []) as Array).duplicate():
		_rodar_rotina(String(nome))


func _rodar_rotina(nome: String) -> void:
	if SSF2Golpes.rotina(self, nome):
		return
	if nome in METODOS_DO_PERSONAGEM:
		match nome:
			"toHelpless":
				_force_end_attack()
				if not no_chao:
					_set_state(DISABLED)
			"toHeavyLand":
				_force_end_attack()
				_set_state(HEAVY_LAND)
			"toLand", "dodgeLand":
				if cs == ATTACKING:
					_force_end_attack()
				_set_state(LAND)
				vel.y = 0.0
			"toIdle":
				_force_end_attack()
				_set_state(IDLE)
			"endAttack":
				_end_attack()
			"jumpToContinue":
				_atk["allow_control"] = false
				_atk["cancel_when_airborne"] = true
				_ir_para("continue", 0)
		return
	var rot: Dictionary = _linha.get("rotinas", {})
	if rot.has(nome):
		_rodar_comandos(rot[nome], 0, _linha, anim)


# --- ajudantes para scripts/ssf2/ssf2_golpes.gd --------------------------------------------------------------

func linha_atual() -> Dictionary:
	return _linha


func var_clipe(nome: String, padrao = null):
	return _vars_clipe.get(nome, padrao)


func var_clipe_set(nome: String, v) -> void:
	_vars_clipe[nome] = v


func global(nome: String):
	return _globais.get(nome)


func segura(tecla: String) -> bool:
	return bool(_held.get(tecla, false))


func ir_para(alvo) -> void:
	_ir_para(alvo, 0)


func soltar_do_chao() -> void:
	if no_chao:
		_unattach_from_ground()


func mudar_golpe(campos: Dictionary) -> void:
	_atualizar_golpe(campos)


## SSF2API.fireProjectile: pede à partida um projétil do lutador (ex.: a caneca, com a bola de fogo do Mario).
func disparar_projetil(nome: String, dx: float, dy: float) -> void:
	var dados_p := {}
	for k in (dados.get("projeteis", {}) as Dictionary):
		var pr: Dictionary = dados["projeteis"][k]
		if String(pr.get("fonte", pr.get("linkage_id", k))) == nome or String(k) == nome or String(pr.get("linkage_id", "")) == nome:
			dados_p = pr
	if dados_p.is_empty():
		return
	_atk["disparou"] = true
	eventos.append({"t": "projetil", "id": nome, "lutador": indice, "pos": pos + Vector2(dx * face, dy), "face": face,
		"dados": dados_p, "stale": float(_atk.get("stale", 1.05)), "golpe": golpe_atual})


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
	if not _linha_do_mario(anim):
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
	var f := int(floorf((x - _baldes_x0) / SSF2Palco.BALDE))
	if f < 0 or f >= _baldes_n:
		return {}
	for j in range(_plat_ini[f], _plat_ini[f + 1]):
		var k := _plat_lista[j]
		if x >= _plat_num[k] - SSF2Palco.EPS and x <= _plat_num[k + 1] + SSF2Palco.EPS:
			var instancia := int(_plat_num[k + 7])
			if not (instancia == _atravessada and _atravessada >= 0):
				var topo := SSF2Palco.y_no_segmento(_plat_num[k + 2], _plat_num[k + 3], _plat_num[k + 4], _plat_num[k + 5], x)
				if not is_nan(topo) and y >= topo and y <= topo + _plat_num[k + 6]:
					return {"tipo": "plataforma", "instancia": instancia, "x_influence": _plat_num[k + 8], "quique": _plat_num[k + 9]}
	return {}


func _terreno_info(x: float, y: float) -> Dictionary:
	var f := int(floorf((x - _baldes_x0) / SSF2Palco.BALDE))
	if f >= 0 and f < _baldes_n:
		for j in range(_sol_ini[f], _sol_ini[f + 1]):
			var k := _sol_lista[j]
			if x >= _sol_num[k] - SSF2Palco.EPS and x <= _sol_num[k + 1] + SSF2Palco.EPS:
				var topo := SSF2Palco.y_no_segmento(_sol_num[k + 2], _sol_num[k + 3], _sol_num[k + 4], _sol_num[k + 5], x)
				if not is_nan(topo) and absf(topo - y) <= 3.0:
					return {"tipo": "solido", "instancia": int(_sol_num[k + 6]), "x_influence": _sol_num[k + 7], "quique": 0.0}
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
	# m_smashTimer: quadros segurando direção ou botão
	if not (_held["UP"] or _held["DOWN"] or _held["LEFT"] or _held["RIGHT"] or _held["BUTTON2"] or _held["BUTTON1"]):
		_smash_timer = 0
	else:
		_smash_timer += 1
	if _attack_delay > 0:
		_attack_delay -= 1
	if cs == ATTACKING:
		_atk["exec"] = int(_atk.get("exec", 0)) + 1
		_atk["refresh_timer"] = int(_atk.get("refresh_timer", 1)) + 1
		var rr := int(_atk.get("refresh", 0))
		if not bool(_atk.get("id_trocado", false)) and rr > 0 and bool(_atk.get("refresh_ready", false)) \
				and int(_atk["refresh_timer"]) % rr == 0:
			_atk["id"] = _novo_uid()
			_atk["id_trocado"] = true
		elif not _hitstun_ou_paralisia():
			_atk["id_trocado"] = false
	# queda deitada: levanta sozinho depois de m_getUpTimer, ou antes com cima/golpe depois de m_crashTimer
	if cs == CRASH_LAND:
		_tick("m_getUpTimer")
		_tick("m_crashTimer")
		if _completo("m_getUpTimer") or ((bool(_pressed["UP"]) or _forced_crash) and _completo("m_crashTimer")):
			_set_state(CRASH_GETUP)
			_ir_para("getup", 0)
		elif _completo("m_crashTimer") and (bool(_pressed["BUTTON2"]) or bool(_pressed["BUTTON1"])) and _tem_rotulo("getup_attack"):
			_attack("getup_attack", 1)
	_tick("m_shieldDelayTimer")
	if cs == SHIELDING:
		_shield_timer += 1
		if _shield_delay > 5 and not _hitstun_ou_paralisia() and _completo("m_shieldDelayTimer"):
			escudo_hp -= 0.56 * 2.0
			if escudo_hp <= 0.0:
				_break_shield()
	if cs == LEDGE_HANG and (bool(_pressed["BUTTON2"]) or bool(_pressed["BUTTON1"])) \
			and _tempo("m_ledgeHangTimer") > int(lit.get("borda_espera", 4)):
		_reset("m_ledgeHangTimer")
		_subir_da_borda(1.0, 15)
		_attack("ledge_attack", 1)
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
	if invencivel > 0:
		invencivel -= 1
	_tick("m_justTechedTimer")


func _check_frame_control() -> void:
	if cs == JUMP_RISING or cs == JUMP_MIDAIR_RISING:
		if vel.y >= -5.0 and bool(_var_clipe("done", true)):
			_set_state(JUMP_FALLING)
	if cs == TUMBLE_FALL and no_chao:
		_ground_bounce_check()
	if cs == AIR_DODGE and no_chao:
		_set_state(LAND)


# --- Character.m_forces ---------------------------------------------------------------------------

func _m_forces() -> void:
	if cs == CAUGHT or _hitstun_ou_paralisia() or cs == DEAD:
		return
	if _in_knockback() and no_chao and vel_kb.y > 0.0:
		vel_kb.y = 0.0
	if vel_kb != Vector2.ZERO:
		for vez in 2:  # a 30 quadros/s o recuo anda duas vezes (Main.FRAMERATE == 30)
			var cai := no_chao and _will_fall_off(pos.x + vel_kb.x, pos.y, 10.0)
			if not ((cs == ATTACKING and not bool(_atk.get("can_fall_off", true))) and cai):
				_attempt_to_move(vel_kb.x, 0.0)
			_attempt_to_move(0.0, vel_kb.y)
			_decel_knockback()
	if cs == FLYING or cs == INJURED:
		if cs == INJURED:
			_tick("m_hitLagLandDelay")
		if hitlag <= 0 and not (cs == INJURED and not _completo("m_hitLagLandDelay") and not _force_tumble_fall):
			if _force_tumble_fall and no_chao:
				_initiate_crash()
			elif (cs == FLYING or _force_tumble_fall) and not no_chao:
				_set_state(TUMBLE_FALL)
			else:
				_set_state(IDLE)
			_reset("m_hitLagLandDelay")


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
	var atacando := cs == ATTACKING
	if cs == CRASH_LAND:
		_ground_bounce_check()
	elif cs == FLYING and no_chao and _net_y() >= 0.0:
		_ground_bounce_check()
	elif cs == INJURED and no_chao and _net_y() >= 0.0 and _completo("m_hitLagStunTimer"):
		_set_state(IDLE)
		vel_kb.y = 0.0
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
	var pousou := false
	if not no_chao and l4:
		pousou = true
		if atacando:
			_atk["has_landed"] = true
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
	# SSF2Event.GROUND_TOUCH: ouvintes dos scripts e o que o setLandingLag pediu
	if pousou and not _ouvintes.is_empty():
		_disparar("GROUND_TOUCH")
	if estava and not no_chao and not _ouvintes.is_empty():
		_disparar("GROUND_LEAVE")
	if pousou and atacando and cs == ATTACKING:
		_tocou_o_chao_no_golpe()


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
	_reset_knockback_decay()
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
		var ease := float(_atk.get("air_ease", -1.0)) if cs == ATTACKING else -1.0
		if not _acabou_de_atravessar and bool(_pressed["DOWN"]) and vel.y < rapida and (vel.y > 0.0 or _net_y() > 0.0) \
				and not (cs == ATTACKING and not bool(_atk.get("allow_fast_fall", false))) and _completo("m_midAirJumpConstantTime") \
				and not (cs in [STUNNED, FROZEN, DIZZY, FLYING, INJURED]):
			vel.y = rapida
			if not (cs == ATTACKING and ease >= 0.0):
				_efeito("effect_fastFall")
		if cs == ATTACKING and ease >= 0.0 and vel.y >= ease:
			vel.y = ease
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
		if bool(_pressed["BUTTON2"]) and bool(_held["DOWN"]) and _attack_delay <= 0:
			_attack("crouch_attack", 1)
		elif not bool(_held["DOWN"]):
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


# --- golpes: Character.m_charAttack / Attack / performAttackChecks ---------------------------------------

func _novo_uid() -> int:  # Utils.getUID
	_uid += 1
	return indice * 1000000 + _uid


func _sem_script() -> bool:  # o estagiário: golpes com os próprios quadros, sem scripts do SSF2
	return not (dados.get("golpes", {}) as Dictionary).is_empty()


# o registro getAttackStats do golpe; no estagiário, o do golpe do Mario que faz a mesma coisa (no ar, o aéreo)
func _dados_do_golpe(rotulo: String) -> Dictionary:
	var ataques: Dictionary = dados.get("ataques", {})
	var g: Dictionary = (dados.get("golpes", {}) as Dictionary).get(rotulo, {})
	if not g.is_empty():
		var nome := String(g["ataque"])
		if not no_chao and g.has("ataque_ar"):
			nome = String(g["ataque_ar"])
		return ataques.get(nome, {})
	return ataques.get(rotulo, {})


func _nao_interrompivel() -> bool:  # Character.isNonInterruptableAttack
	return cs == ATTACKING and not bool(_atk.get("iasa", false))


func _flip_para(esq: bool, dir: bool) -> void:  # Character.attackFlipCheck
	if esq and not dir:
		face = -1
	elif dir and not esq:
		face = 1


# Character.Attack
func _attack(rotulo: String, tipo: int) -> void:
	var nome := rotulo
	if not no_chao and tipo == 2 and not rotulo.ends_with("_air") and _tem_rotulo(rotulo + "_air"):
		nome = rotulo + "_air"
	if not _tem_rotulo(nome):
		return
	var d := _dados_do_golpe(nome)
	_buffer = {}
	_timers_script.clear()
	_ouvintes.clear()
	_vars_clipe.clear()
	_atk = {"frame": nome, "tipo": tipo, "id": _novo_uid(), "stale_id": _novo_uid(), "exec": 0, "refresh_timer": 1,
		"refresh_ready": false, "refresh": int(d.get("refreshRate", 0)), "stale": SSF2Motor.fator_stale(fila_stale, nome),
		"is_forward": face > 0, "carga": 0, "carga_max": int(d.get("chargetime_max", 0)),
		"allow_control": bool(d.get("allowControl", false)), "allow_control_ground": bool(d.get("allowControlGround", false)),
		"x_speed_decay": float(d.get("xSpeedDecay", 0.0)), "x_speed_decay_air": float(d.get("xSpeedDecayAir", 0.0)),
		"x_speed_accel": float(d.get("xSpeedAccel", 0.0)), "x_speed_accel_air": float(d.get("xSpeedAccelAir", 0.0)),
		"x_speed_cap": float(d.get("xSpeedCap", -1.0)), "air_ease": float(d.get("air_ease", -1.0)),
		"can_fall_off": bool(d.get("canFallOff", true)), "cancel_when_airborne": bool(d.get("cancelWhenAirborne", false)),
		"is_air": not no_chao, "has_landed": false, "attack_delay": int(d.get("attackDelay", 0)),
		"allow_fast_fall": bool(d.get("allowFastFall", false)), "dados": d}
	golpe_atual = nome
	_jab_guardado = false
	ja_acertou.clear()
	_box_override.clear()
	_landing_lag = null
	if no_chao and not bool(d.get("maintainSpeed", false)):
		_running_speed_level = false
		_speed_timer = 0
	if bool(d.get("chargeClick", false)):
		eventos.append({"t": "som", "id": "chargeclick", "lutador": indice})
	if cs != ATTACKING:
		_set_state(ATTACKING)
	else:
		_tocar(nome, true)
	if (_linha.get("scripts", {}) as Dictionary).is_empty():
		# sem script: o aéreo do estagiário pousa como o toLand do SSF2; o som do golpe é o do Mario
		if not no_chao:
			_landing_lag = false
		_som_do_golpe("attackSound1_id", "som")


func _som_do_golpe(chave: String, tipo: String) -> void:
	var d: Dictionary = _atk.get("dados", {})
	var som = d.get(chave)
	if som is String:
		if tipo == "voz":
			eventos.append({"t": "voz", "lutador": indice, "id": som})
		else:
			eventos.append({"t": "som", "id": som, "lutador": indice})


func _atualizar_golpe(campos: Dictionary) -> void:  # SSF2API.updateAttackStats
	var mapa := {"allowControl": "allow_control", "allowControlGround": "allow_control_ground",
		"cancelWhenAirborne": "cancel_when_airborne", "air_ease": "air_ease", "canFallOff": "can_fall_off",
		"xSpeedDecay": "x_speed_decay", "xSpeedDecayAir": "x_speed_decay_air", "xSpeedCap": "x_speed_cap",
		"xSpeedAccel": "x_speed_accel", "xSpeedAccelAir": "x_speed_accel_air", "refreshRate": "refresh",
		"allowFastFall": "allow_fast_fall", "superArmor": "super_armor", "rotate": "rotate"}
	for k in campos:
		if mapa.has(k):
			var v = campos[k]
			if v is bool or v is float or v is int:
				_atk[mapa[k]] = v


func _m_char_attack() -> void:
	var esq := bool(_held["LEFT"])
	var dir := bool(_held["RIGHT"])
	var cima := bool(_held["UP"])
	var baixo := bool(_held["DOWN"])
	var golpe := bool(_pressed["BUTTON2"])
	var especial := bool(_pressed["BUTTON1"])
	# jab do estagiário: a, a2, a3 em sequência; o J apertado durante o soco fica guardado até o quadro ativo
	# passar (Character.processControlsBuffer). Do a3, o J guardado ou segurado leva à rajada (o jab do Meta Knight)
	if cs == ATTACKING and _sem_script() and golpe_atual in ["a", "a2", "a3"]:
		if golpe:
			_jab_guardado = true
			golpe = false
		var segue := _jab_guardado or (golpe_atual == "a3" and bool(_held["BUTTON2"]))
		if segue and _passou_do_ativo() and (golpe_atual != "a3" or _tem_rotulo("a_rajada")):
			var proximo := {"a": "a2", "a2": "a3", "a3": "a_rajada"}[golpe_atual] as String
			_force_end_attack()
			_attack(proximo, 1)
	if (golpe or especial) and _livre([ATTACKING, JUMP_CHAMBER]) and not _nao_interrompivel() and _attack_delay <= 0:
		if no_chao:
			if cs == CROUCH and not cima:
				if golpe and baixo and not esq and not dir and _smash_timer < 4 and _crouch_length < 3 and absf(vel.x) < 0.5:
					_attack("a_down", 1)
				elif especial:
					_especial(esq, dir, cima, baixo)
			elif especial and cs != JUMP_CHAMBER:
				_especial(esq, dir, cima, baixo)
			elif golpe and cs != JUMP_CHAMBER:
				_golpe_no_chao(esq, dir, cima, baixo)
			elif especial and cs == JUMP_CHAMBER and cima:
				_flip_para(esq, dir)
				_attack("b_up", 2)
		elif golpe:
			_golpe_no_ar(esq, dir, cima, baixo)
		elif especial:
			_especial(esq, dir, cima, baixo)
	_carga_do_smash()
	_talvez_carregar()
	_checar_golpe()


func _passou_do_ativo() -> bool:
	var a: Dictionary = (dados.get("animacoes", {}) as Dictionary).get(anim, {})
	var cx: Array = a.get("caixas", [])
	var ultimo := -1
	for i in cx.size():
		if not (cx[i].get("atk", {}) as Dictionary).is_empty():
			ultimo = i
	return ultimo >= 0 and quadro > ultimo


func _especial(esq: bool, dir: bool, cima: bool, baixo: bool) -> void:
	if esq != dir:
		_flip_para(esq, dir)
		if cima:
			_attack("b_up", 2)
		elif baixo:
			_attack("b_down", 2)
		else:
			_attack("b_forward", 2)
	elif baixo:
		_attack("b_down", 2)
	elif cima:
		_attack("b_up", 2)
	else:
		_attack("b", 2)


func _golpe_no_chao(esq: bool, dir: bool, cima: bool, baixo: bool) -> void:
	var maxx := _st("max_xSpeed")
	if cima and not (cs == JUMP_CHAMBER and (esq or dir)) and _smash_timer < 4:
		if cs == DASH and absf(vel.x) > maxx:
			vel.x = maxx if vel.x > 0.0 else -maxx
		_attack("a_up", 1)
	elif cima:
		if cs == DASH and vel.x != 0.0:
			vel.x = maxx if vel.x > 0.0 else -maxx
		_attack("a_up_tilt", 1)
	elif esq != dir and _smash_timer < 5 and (cs != DASH or _frames_no_estado <= 2) and cs != JUMP_CHAMBER:
		if cs == DASH:
			vel.x = 0.0
		_flip_para(esq, dir)
		_attack("a_forwardsmash", 1)
	elif cs != JUMP_CHAMBER and ((esq and not dir and face < 0) or (dir and not esq and face > 0)):
		if not _running_speed_level and cs != DASH:
			_attack("a_forward_tilt", 1)
		else:
			_attack("a_forward", 1)
	elif _smash_timer < 4 and baixo and cs != DASH and cs != JUMP_CHAMBER:
		_attack("a_down", 1)
	elif cs != DASH and cs != JUMP_CHAMBER:
		if esq != dir:
			_flip_para(esq, dir)
			_attack("a_forward_tilt", 1)
		elif baixo:
			_attack("crouch_attack", 1)
		else:
			_attack("a", 1)


func _golpe_no_ar(esq: bool, dir: bool, cima: bool, baixo: bool) -> void:
	if baixo:
		_attack("a_air_down", 1)
	elif (esq and not dir and face < 0) or (dir and not esq and face > 0):
		_attack("a_air_forward", 1)
	elif (esq and not dir and face > 0) or (dir and not esq and face < 0):
		_attack("a_air_backward", 1)
	elif cima:
		_attack("a_air_up", 1)
	else:
		_attack("a_air", 1)


# Character.m_charAttack (carga): no rótulo "charging", segurando o botão a carga sobe até chargetime_max;
# solto (ou no máximo) vai para "attack" ("attack2" com carga máxima, se houver)
func _carga_do_smash() -> void:
	if cs != ATTACKING or int(_atk.get("carga_max", 0)) <= 0:
		return
	var rot: Dictionary = _linha.get("rotulos", {})
	if not rot.has("charging"):
		return
	var segurando := bool(_held["BUTTON2"]) or bool(_held["BUTTON1"])
	var no_carregar := rotulo_atual() == "charging"
	var c := int(_atk["carga"])
	var m := int(_atk["carga_max"])
	if c >= m or (not segurando and no_carregar):
		if not (rotulo_atual() in ["attack", "attack2", "finish"]):
			_ir_para("attack2" if c >= m and rot.has("attack2") else "attack", 0)
	elif c < m and no_carregar:
		_atk["carga"] = c + 1


# K segurado (design de 2026-10-30): o especial de hoje do estagiário começa na hora; se o K ainda está apertado no
# passo W = jumpStartup (o prazo que o SSF2 usa entre pulo curto e alto) e ele não acertou nem disparou, vira o
# carregado (Soco Gigante do DK, Skull Bash do Pikachu, golpe para baixo do Ichigo), que carrega pelo rótulo "charging"
func _talvez_carregar() -> void:
	if cs != ATTACKING or not a_tem_golpes():
		return
	var base := golpe_atual.trim_suffix("_air")
	if not (base in ["b", "b_forward", "b_down"]):
		return
	_atk["passos_k"] = int(_atk.get("passos_k", 0)) + 1
	if int(_atk["passos_k"]) != int(stats.get("jumpStartup", 0)):
		return
	if not bool(_held["BUTTON1"]) or not ja_acertou.is_empty() or bool(_atk.get("disparou", false)):
		return
	var alvo := base + "_carregado"
	if not no_chao and not _tem_rotulo(alvo + "_air"):
		return  # o golpe para baixo do Ichigo não carrega no ar
	_force_end_attack()
	_attack(alvo, 2)


# estagiário (sem rótulo "charging"): o smash segura o primeiro quadro enquanto o botão fica apertado, até o
# chargetime_max do Mario
func _carregando_sem_rotulo() -> bool:
	var m := int(_atk.get("carga_max", 0))
	if m <= 0 or quadro != 0 or bool(_atk.get("carga_solta", false)) or (_linha.get("rotulos", {}) as Dictionary).has("charging"):
		return false
	if (bool(_held["BUTTON2"]) or bool(_held["BUTTON1"])) and int(_atk["carga"]) < m:
		_atk["carga"] = int(_atk["carga"]) + 1
		return true
	_atk["carga_solta"] = true
	return false


func _speed_cap() -> float:  # Utils.getSpeedCap(XSpeedCap, MaxJumpSpeed)
	var cap := float(_atk.get("x_speed_cap", -1.0))
	return cap if cap >= 0.0 else _st("max_jumpSpeed")


# Character.performAttackChecks (controle e freio durante o golpe)
func _checar_golpe() -> void:
	if cs != ATTACKING:
		return
	if not no_chao and bool(_atk.get("cancel_when_airborne", false)) and (not bool(_atk.get("is_air", false)) or bool(_atk.get("has_landed", false))):
		_force_end_attack()
		return
	var esq := bool(_held["LEFT"])
	var dir := bool(_held["RIGHT"])
	var controle := (not no_chao and bool(_atk.get("allow_control", false))) \
		or (no_chao and bool(_atk.get("allow_control", false)) and bool(_atk.get("allow_control_ground", false)))
	if controle and esq != dir:
		var sinal := 1.0 if dir else -1.0
		var cap := _speed_cap()
		var antes := vel.x
		var acel := float(_atk.get("x_speed_accel" if no_chao else "x_speed_accel_air", 0.0))
		if acel == 0.0:
			acel = _st("accel_rate" if no_chao else "accel_rate_air")
		if vel.x * sinal < cap:
			vel.x += acel * sinal
		if vel.x != antes and vel.x * sinal > cap:
			vel.x = cap * sinal
		elif vel.x * sinal > cap:
			var dec := float(_atk.get("x_speed_decay" if no_chao else "x_speed_decay_air", 0.0))
			if dec != 0.0:
				_decel(dec)
			elif no_chao:
				_decel(_st("decel_rate"))
	elif no_chao:
		var dec := float(_atk.get("x_speed_decay", 0.0))
		_decel(dec if dec != 0.0 else _st("decel_rate"))
	else:
		var dec := float(_atk.get("x_speed_decay_air", 0.0))
		_decel(dec if dec != 0.0 else _st("decel_rate_air"))
	var cap2 := float(_atk.get("x_speed_cap", -1.0))
	if cap2 >= 0.0 and absf(vel.x) > cap2:
		vel.x = cap2 if vel.x > 0.0 else -cap2


# SSF2CharacterExt.setLandingLag: true → no chão pula para "continue"; false → pouso normal (Character.toLand)
func _set_landing_lag(sim: bool) -> void:
	_landing_lag = sim
	if no_chao:
		_tocou_o_chao_no_golpe()


func _tocou_o_chao_no_golpe() -> void:
	if _landing_lag == null:
		return
	if bool(_landing_lag):
		_landing_lag = null
		_atk["allow_control"] = false
		_atk["cancel_when_airborne"] = true
		_ir_para("continue", 0)
	else:
		_landing_lag = null
		_force_end_attack()
		_set_state(LAND)
		vel.y = 0.0


# --- acertos: Character.takeDamage / handleHit ------------------------------------------------------------

func id_do_golpe() -> int:
	return int(_atk.get("id", -1)) if cs == ATTACKING else -1


func ja_recebeu(id_golpe: int) -> bool:
	return id_golpe >= 0 and _ids_recebidos.has(id_golpe)


func pode_ser_atingido() -> bool:
	return not (cs in [DEAD, REVIVAL, STAR_KO, SCREEN_KO]) and intangivel == 0 and invencivel == 0


func no_escudo() -> bool:
	return cs == SHIELDING


## Caixas de golpe do quadro atual no mundo: {"rect", "caixa", "dados"} com os valores-padrão do AttackDamage,
## o que os scripts mudaram (updateAttackBoxStats) e o stale/carga do golpe.
func caixas_ataque() -> Array:
	if cs != ATTACKING or golpe_atual == "":
		return []
	var atk: Dictionary = caixas_do_quadro().get("atk", {})
	if atk.is_empty():
		return []
	var d: Dictionary = _atk.get("dados", {})
	var caixas_dados: Dictionary = d.get("attackBoxes", {})
	var cfg: Dictionary = (dados.get("golpes", {}) as Dictionary).get(golpe_atual, {})
	var nomes: Array = atk.keys()
	nomes.sort()
	var out := []
	for nome in nomes:
		var nome_dados := String(cfg.get("caixa", nome)) if not cfg.is_empty() else String(nome)
		var base: Dictionary = caixas_dados.get(nome_dados, {})
		if base.is_empty():
			continue
		var g := SSF2Motor.ataque_completo(base)
		var n := 1 if nome_dados == "attackBox" else int(nome_dados.trim_prefix("attackBox"))
		var o: Dictionary = _box_override.get(n, {})
		for k in o:
			g[k] = o[k]
		g["staleMultiplier"] = float(_atk.get("stale", 1.05))
		g["chargetime"] = int(_atk.get("carga", 0))
		g["chargetime_max"] = int(_atk.get("carga_max", 0))
		g["isForward"] = bool(_atk.get("is_forward", true))
		g["xloc"] = pos.x
		g["yloc"] = pos.y
		out.append({"rect": _ret_no_mundo(atk[nome]), "caixa": nome_dados, "dados": g})
	return out


func _classe(k: String) -> float:
	var cl: Dictionary = (SSF2Motor.dados().get("personagem", {}) as Dictionary).get("classe", {})
	return float(cl.get(k, 0.0))


static func _base360(a: float) -> float:  # Utils.forceBase360
	return fposmod(a, 360.0)


static func _angulo_entre(dx: float, dy: float) -> float:  # Utils.getAngleBetween (y para cima)
	return _base360(rad_to_deg(atan2(-dy, dx)))


# Utils.calculateAttackDirection + Utils.calculateReversedAngle
func _direcao_do_golpe(g: Dictionary) -> float:
	var d := float(g.get("direction", 0.0))
	var a := d
	if not bool(g.get("isForward", true)):
		a = 180.0 - a
	a = _base360(a)
	if bool(g.get("reversableAngle", true)) and d >= 0.0:
		var tras := d > 90.0 and d < 270.0
		var x := cos(deg_to_rad(a))
		var y := -sin(deg_to_rad(a))
		var xloc := float(g.get("xloc", pos.x))
		if pos.x != xloc:
			x = absf(x) if pos.x > xloc else -absf(x)
			if tras:
				x *= -1.0
			a = _angulo_entre(x, y)
	return a


func _aplicar_recuo(v: float, a: float) -> void:  # InteractiveSprite.applyKnockbackSpeed
	vel_kb = Vector2(v * cos(deg_to_rad(a)), -v * sin(deg_to_rad(a)))
	_reset_knockback_decay()


func _reset_knockback_decay() -> void:  # InteractiveSprite.resetKnockbackDecay: m_weight2 contra o recuo
	var w2 := float((SSF2Motor.dados().get("personagem", {}) as Dictionary).get("weight2", 0.177888))
	var ang := _angulo_entre(vel_kb.x, vel_kb.y)
	kb_decaimento = Vector2(-w2 * cos(deg_to_rad(ang)), w2 * sin(deg_to_rad(ang)))


## Character.takeDamage: dano, congelamento, recuo, hitlag, estado e eventos. Devolve
## {"dano", "kb", "angulo", "velocidade", "hitstun", "hitlag"} ou {} se o golpe não vale.
func receber_golpe(g: Dictionary, atacante, area: Rect2 = Rect2()) -> Dictionary:
	if not pode_ser_atingido():
		return {}
	var antes := dano
	var estado_antes := cs
	var carga_dano := SSF2Motor.dano_carregado(float(g.get("damage", 0.0)), float(g.get("chargetime", 0)),
		float(g.get("chargetime_max", 0)), float(g.get("charge_damageMultiplier", 1.0)))
	var aplicado := carga_dano * float(g.get("staleMultiplier", 1.05))
	if float(g.get("damage", 0.0)) > 0.0 and aplicado <= 0.0:
		aplicado = 1.0
	dano = minf(dano + aplicado, 999.0)
	if estado_antes == ATTACKING and bool(_atk.get("super_armor", false)) and not bool(g.get("bypassSuperArmor", false)):
		# Character.takeDamage com super armadura: Power, KBConstant e HasEffect zerados — só o dano entra
		if atacante != null:
			_ids_recebidos.append(int(atacante.id_do_golpe()))
		if g.get("effectSound") is String:
			eventos.append({"t": "som", "id": g["effectSound"], "lutador": indice})
		_atualizar_publicos()
		return {"dano": aplicado, "kb": 0.0, "angulo": 0.0, "velocidade": 0.0, "hitstun": 0, "hitlag": 0}
	if atacante != null:
		_ids_recebidos.append(int(atacante.id_do_golpe()))
		if _ids_recebidos.size() > 32:
			_ids_recebidos.pop_front()
	if estado_antes == LEDGE_HANG:
		_unattach_from_ledge()
		_ledge = {}
	if agarrando != null:
		var solto = agarrando
		agarrando = null
		if solto.cs == CAUGHT:
			solto.agarrado_por = null
			solto._set_state(IDLE)
	if estado_antes == CAUGHT and agarrado_por != null:
		if agarrado_por.agarrando == self:
			agarrado_por.agarrando = null
		agarrado_por = null
	if estado_antes == SHIELDING:
		_deactivate_shield()
	if estado_antes == ATTACKING:
		golpe_atual = ""
		_landing_lag = null
	_jump_count = mini(_jump_count, int(stats.get("max_jump", 1)))
	_congelado = true
	hitstun = SSF2Motor.hitstun(float(g.get("hitStun", -1.0)), aplicado, bool(g.get("shock", false)), estado_antes == CROUCH)
	var carregando := estado_antes == ATTACKING and rotulo_atual() == "charging" and int(_atk.get("tipo", 0)) == 1
	var kb := SSF2Motor.knockback(float(g.get("kbConstant", 100.0)), float(g.get("power", 0.0)), float(g.get("weightKB", 0.0)),
		carga_dano, antes, _st("weight1", 100.0), carregando, _st("damageRatio", 1.0), float(g.get("attackRatio", 1.0)))
	var v := SSF2Motor.velocidade(kb)
	var limiar := _classe("HEAVY_KNOCKBACK_THRESHOLD")
	_force_tumble_fall = estado_antes != CRASH_LAND and (v >= limiar or bool(g.get("forceTumbleFall", false)))
	var hl := SSF2Motor.hitlag(kb, float(g.get("hitLag", -1.0)))
	if hitlag <= 0 or hl > hitlag:
		hitlag = hl
	if _force_tumble_fall:
		_finish("m_hitLagLandDelay")
	_reset("m_hitLagStunTimer")
	_atk = {}
	if v < limiar or hitlag < int(_classe("HEAVY_KNOCKBACK_HITLAG_THRESHOLD")):
		if _rng.randf() > 0.6:
			_som_do_personagem("hurt")
		_set_state(INJURED)
		if float(g.get("power", 0.0)) >= 1000.0:
			eventos.append({"t": "tremor", "forca": 6})
	else:
		_som_do_personagem("hurtBad" if v > 24.0 else "hurt")
		_set_state(FLYING)
		if dano >= 100.0:
			eventos.append({"t": "torcida", "lutador": indice})
		if v > _classe("CROWD_AWE_KNOCKBACK_THRESHOLD"):
			eventos.append({"t": "clarao"})
			eventos.append({"t": "tremor", "forca": 12})
	if float(g.get("camShake", 0.0)) > 0.0:
		eventos.append({"t": "tremor", "forca": int(g.get("camShake", 0))})
	if float(g.get("dizzy", 0.0)) > 0.0 and cs != DIZZY:
		_set_state(DIZZY)
		_dizzy_timer = float(g.get("dizzy", 0.0)) + 0.6 * dano
		_reset("m_stunCancelTimer")
	var ang := _direcao_do_golpe(g)
	if no_chao and ang > 180.0 and ang < 360.0 and not (bool(g.get("forceTumbleFall", false)) and not bool(g.get("meteorBounce", true))):
		if ang >= 260.0 and ang <= 280.0:
			hitlag = roundi(hitlag * 1.2)
		ang = 360.0 - ang
	ang = _base360(ang)
	_aplicar_recuo(v, ang)
	if absf(vel_kb.x) > 0.01:
		if face < 0 and ang > 90.0 and ang < 270.0:
			face = 1
		elif face > 0 and (ang < 90.0 or ang > 270.0):
			face = -1
	else:
		face = -1 if bool(g.get("isForward", true)) else 1
	if no_chao and vel_kb.y < 0.0:
		_unattach_from_ground()
	_can_bounce = bool(g.get("meteorBounce", true)) and ang >= 200.0 and ang <= 340.0
	_has_bounced = false
	if g.get("effectSound") is String:
		eventos.append({"t": "som", "id": g["effectSound"], "lutador": indice})
	if g.get("effect_id") is String and bool(g.get("hasEffect", true)):
		var esc := 0.25 + 0.75 * minf(float(g.get("damage", 0.0)) / 16.0, 1.0)
		var centro := area.get_center() if area.size != Vector2.ZERO else pos + Vector2(0, -_st("height") * 0.5)
		eventos.append({"t": "efeito", "id": g["effect_id"], "pos": centro, "face": 1 if bool(g.get("isForward", true)) else -1,
			"escala": esc, "rotacao": -ang if bool(g.get("isForward", true)) else -(180.0 - ang), "lutador": indice})
	_atualizar_publicos()
	return {"dano": aplicado, "kb": kb, "angulo": ang, "velocidade": v, "hitstun": hitstun, "hitlag": hitlag}


## Projectile.handleHit: o golpe que soltou o projétil entra na fila de golpes repetidos do dono (uma vez).
func acertou_projetil(golpe: String, id_projetil: int) -> void:
	var sid := -id_projetil
	if not _stale_ids.has(sid):
		SSF2Motor.enfileirar(fila_stale, golpe)
		_stale_ids.append(sid)


## Character.handleHit: o golpe entra na fila de golpes repetidos (uma vez por golpe) e o atacante congela.
func acertou(vitima, g: Dictionary) -> void:
	_atk["refresh_ready"] = true
	var sid := int(_atk.get("stale_id", -1))
	if not _stale_ids.has(sid):
		SSF2Motor.enfileirar(fila_stale, golpe_atual)
		_stale_ids.append(sid)
		if _stale_ids.size() > 32:
			_stale_ids.pop_front()
	_atk["stale"] = SSF2Motor.fator_stale(fila_stale, golpe_atual)
	ja_acertou[vitima.indice] = int(_atk.get("id", -1))
	if cs != GRABBING:
		_congelado = true
		hitstun = SSF2Motor.hitstun_proprio(float(g.get("selfHitStun", -1.0)), SSF2Motor.dano_carregado(float(g.get("damage", 0.0)),
			float(g.get("chargetime", 0)), float(g.get("chargetime_max", 0)), float(g.get("charge_damageMultiplier", 1.0))))
	_atualizar_publicos()


# Character.checkHitLag
func _check_hit_lag() -> void:
	if not _hitstun_ou_paralisia() and hitlag > 0:
		hitlag -= 1
		_tick("m_hitLagStunTimer")
		if no_chao and cs == INJURED and _net_y() >= 0.0 and not _completo("m_hitLagLandDelay"):
			hitlag = 0
	elif not _hitstun_ou_paralisia() and hitlag <= 0:
		_finish("m_hitLagLandDelay")


# Character.checkHitStun: o congelamento conta para baixo no fim do passo
func _check_hit_stun() -> void:
	if not _congelado:
		return
	hitstun -= 1
	if hitstun < 0:
		hitstun = 0
		_congelado = false


# Character.initiateCrash: cai deitado
func _initiate_crash() -> void:
	_forced_crash = false
	_tumbled_crash = cs == FLYING or cs == TUMBLE_FALL
	if cs != CRASH_LAND and cs != CRASH_GETUP:
		_reset("m_crashTimer")
		_reset("m_getUpTimer")
	var voando := cs == FLYING
	_set_state(CRASH_LAND)
	if voando:
		_ir_para("bounce", 0)


# Character.groundBounceCheck (sem tech: Task 8)
func _ground_bounce_check() -> void:
	if cs == CRASH_LAND and _tumbled_crash and quadro <= 2 and bool(_pressed["SHIELD"]) and not _hitstun_ou_paralisia():
		_perform_ground_tech()
	elif (cs == FLYING or cs == TUMBLE_FALL) and _can_tech and not _has_bounced and _tech_ready and not _hitstun_ou_paralisia():
		_perform_ground_tech()
	elif cs == FLYING and _can_bounce and _net_y() >= _st("max_ySpeed") - 1.0:
		_to_bounce()
	elif cs == FLYING or cs == TUMBLE_FALL:
		_initiate_crash()


# Character.toBounce: o golpe para baixo quica no chão
func _to_bounce() -> void:
	_force_end_attack()
	_set_state(FLYING)
	_aplicar_recuo(vel_kb.length(), _angulo_entre(vel_kb.x, -absf(vel_kb.y)))
	vel.y = -12.0
	_unattach_from_ground()
	_can_bounce = false
	_has_bounced = true
	hitlag = 0
	var v := -12.0
	var g := _st("gravity")
	while v < 12.0 and g > 0.0:
		hitlag += 1
		v += g


# --- escudo: Character.initShield / m_charShield / takeShieldDamage / m_breakShield --------------------------

func _m_char_shield() -> void:
	var segura := bool(_held["SHIELD"])
	var apertou := bool(_pressed["SHIELD"])
	if not no_chao and apertou and _livre([ATTACKING]) and not _nao_interrompivel() and not _landing_skidding_chambering() \
			and _completo("m_justTechedTimer") and not (cs in [AIR_DODGE, TUMBLE_FALL, DISABLED]):
		_init_air_dodge()
	elif segura and no_chao and _livre() and not _landing_skidding_chambering() and cs != TUMBLE_FALL:
		_init_shield()
	elif not segura and cs == SHIELDING and not _hitstun_ou_paralisia() and _completo("m_shieldDelayTimer") and _shield_timer > 0:
		_deactivate_shield()
		_reset("m_shieldDropLag")
		_set_state(SHIELD_DROP)
		_ir_para("shielddrop", 0)
	if cs in [SHIELDING, DODGE_ROLL, AIR_DODGE, SIDESTEP_DODGE]:
		_shield_delay += 1
	if cs == SHIELDING:
		var esq := bool(_pressed["LEFT"])
		var dir := bool(_pressed["RIGHT"])
		var pode_esquivar := _completo("m_shieldDelayTimer") and not _hitstun_ou_paralisia() and no_chao \
			and not bool(_pressed["GRAB"]) and bool(stats.get("canDodge", true))
		if _jump_count < int(stats.get("max_jump", 1)) and _pulo_apertado() and _completo("m_shieldDelayTimer"):
			_deactivate_shield()
			_jump_chamber()
		elif esq and not dir and pode_esquivar:
			_init_dodge_roll(false)
		elif dir and not esq and pode_esquivar:
			_init_dodge_roll(true)
		elif bool(_pressed["DOWN"]) and pode_esquivar:
			_init_sidestep()
	if cs == SHIELD_DROP:
		_tick("m_shieldDropLag")
		if _completo("m_shieldDropLag"):
			_set_state(IDLE)
	if cs != SHIELDING and escudo_hp < 100.0 and not (cs in [DODGE_ROLL, AIR_DODGE, SIDESTEP_DODGE, GRABBING]):
		escudo_hp = minf(100.0, escudo_hp + 0.14 * 2.0)


func _init_shield() -> void:  # Character.initShield
	if escudo_hp < 25.0:
		escudo_hp = 25.0
	_shield_timer = 0
	_shield_delay = 0
	eventos.append({"t": "som", "id": "shield_brawl", "lutador": indice})
	if cs == DASH:
		vel.x = 0.0
	_set_state(SHIELDING)


func _deactivate_shield() -> void:  # Character.m_deactivateShield
	if cs == SHIELDING:
		_shield_timer = 0


## Character.takeShieldDamage: o golpe no escudo gasta escudo, empurra, congela e atordoa o escudo.
func receber_no_escudo(g: Dictionary, atacante) -> bool:
	if cs != SHIELDING or invencivel != 0:
		return false
	if atacante != null:
		_ids_recebidos.append(int(atacante.id_do_golpe()))
	var carga_dano := SSF2Motor.dano_carregado(float(g.get("damage", 0.0)), float(g.get("chargetime", 0)),
		float(g.get("chargetime_max", 0)), float(g.get("charge_damageMultiplier", 1.0)))
	var base_escudo := float(g.get("shieldDamage", -1.0))
	var dano_escudo := (base_escudo if base_escudo >= 0.0 else carga_dano) * float(g.get("staleMultiplier", 1.05))
	if dano_escudo <= 0.0 and float(g.get("damage", 0.0)) > 0.0:
		dano_escudo = 1.0
	eventos.append({"t": "som", "id": String(g.get("shieldSound", "shieldhit")), "lutador": indice})
	escudo_hp -= dano_escudo * 0.7 * 2.0
	# empurrão: 0,35 × min(20, velocidade do recuo sem dano), na direção do golpe, sem subir
	var kb := SSF2Motor.knockback(float(g.get("kbConstant", 100.0)), float(g.get("power", 0.0)), float(g.get("weightKB", 0.0)),
		0.0, 0.0, _st("weight1", 100.0), false, _st("damageRatio", 1.0), float(g.get("attackRatio", 1.0)))
	var v := minf(20.0, SSF2Motor.velocidade(kb))
	var ang := _direcao_do_golpe(g)
	vel_kb = Vector2(v * 0.35 * cos(deg_to_rad(ang)), 0.0)
	var xloc := float(g.get("xloc", pos.x))
	if bool(g.get("reversableAngle", true)) and float(g.get("direction", 0.0)) >= 0.0 and pos.x != xloc:
		vel_kb.x = absf(vel_kb.x) if pos.x > xloc else -absf(vel_kb.x)
	var w2 := float((SSF2Motor.dados().get("personagem", {}) as Dictionary).get("weight2", 0.177888))
	var a2 := _angulo_entre(vel_kb.x, vel_kb.y)
	kb_decaimento = Vector2(-w2 * cos(deg_to_rad(a2)), w2 * sin(deg_to_rad(a2)))
	_congelado = true
	hitstun = SSF2Motor.hitstun(float(g.get("hitStun", -1.0)), dano_escudo, bool(g.get("shock", false)), false)
	_reset("m_shieldDelayTimer")
	_timer("m_shieldDelayTimer")[1] = int(floor(round((carga_dano + 4.45) / 2.235) * float(g.get("shieldStunMultiplier", 1.0)) / 2.0))
	var quebrou := escudo_hp <= 0.0
	eventos.append({"t": "escudo", "lutador": indice, "quebrou": quebrou})
	if quebrou:
		_break_shield()
	_atualizar_publicos()
	return true


func _break_shield() -> void:  # Character.m_breakShield
	_deactivate_shield()
	_set_state(IDLE)
	vel = Vector2.ZERO
	vel_kb = Vector2.ZERO
	escudo_hp = 60.0
	_congelado = false
	hitstun = 0
	var g := SSF2Motor.ataque_completo({"power": _st("shieldBreakPower", 14.0), "kbConstant": _st("shieldBreakKBConstant", 100.0),
		"weightKB": _st("shieldBreakWeightKB", 40.0), "isForward": face < 0, "direction": 90, "dizzy": 90, "xloc": pos.x,
		"yloc": pos.y, "staleMultiplier": 1.0})
	receber_golpe(g, null)
	eventos.append({"t": "som", "id": "shieldbreak", "lutador": indice})
	eventos.append({"t": "escudo", "lutador": indice, "quebrou": true})
	_dizzy_shield = true
	invencivel = 15


# Character.m_checkInvincible: invencível ou intangível, setBrightness(m_invincibleBrightness), que sobe 3 por quadro
# até passar de 50, desce até passar de 15 e volta; sem os dois, sem brilho (turnOffInvincibility → setBrightness(0))
func _m_check_invincible() -> void:
	if invencivel == 0 and intangivel == 0:  # intangivel -1: setIntangibility(true), sem prazo
		brilho = 0.0
		return
	brilho = float(_brilho_inv)
	_brilho_inv += 3 if _brilho_sobe else -3
	if _brilho_sobe and _brilho_inv >= 50:
		_brilho_sobe = false
	elif not _brilho_sobe and _brilho_inv <= 15:
		_brilho_sobe = true


# Character.m_checkDizzy: tonto conta para baixo no chão
func _m_check_dizzy() -> void:
	if cs != DIZZY:
		return
	_tick("m_stunCancelTimer")
	if not no_chao and _completo("m_stunCancelTimer") and not _dizzy_shield:
		_set_state(TUMBLE_FALL)
		return
	if not no_chao:
		return
	if anim != "dizzy":
		_tocar("dizzy")
	_finish("m_stunCancelTimer")
	_dizzy_timer -= 1.0
	if not _dizzy_shield:
		var l1 := _struggle(3)
		if l1 > 0:
			_dizzy_timer -= l1 - 1
	if _dizzy_timer <= 0.0:
		_dizzy_timer = 0.0
		_dizzy_shield = false
		_set_state(IDLE)


func _struggle(quanto: int = 4) -> int:  # Character.Struggle (o padrão do parâmetro é 4)
	var l2 := 0
	if bool(_pressed["UP"]) or bool(_pressed["DOWN"]) or bool(_pressed["LEFT"]) or bool(_pressed["RIGHT"]):
		l2 += quanto
	if bool(_pressed["BUTTON2"]):
		l2 += quanto
	if bool(_pressed["BUTTON1"]):
		l2 += quanto
	return l2


# --- esquivas e rolamentos: initDodgeRoll / initSideStepDodge / initAirDodge / initRoll / m_charRoll ---------------

func _init_dodge_roll(direita: bool) -> void:
	if cs == ATTACKING:
		_force_end_attack()
	_deactivate_shield()
	eventos.append({"t": "som", "id": "roll_brawl", "lutador": indice})
	var olhava := face > 0
	face = -1 if direita else 1  # rola de costas para onde vai (m_faceLeft para rolar à direita)
	_roll_timer = maxi(1, int(_st("dodgeStartup", 0.0)) + 1)
	_set_state(DODGE_ROLL)
	if ((olhava and bool(_held["RIGHT"])) or (not olhava and bool(_held["LEFT"]))) and (_linha.get("rotulos", {}) as Dictionary).has("forward"):
		_ir_para("forward", 0)
	vel = Vector2.ZERO
	vel_kb = Vector2.ZERO


func _init_sidestep() -> void:
	if cs == ATTACKING:
		_force_end_attack()
	_deactivate_shield()
	eventos.append({"t": "som", "id": "brawl_dodge", "lutador": indice})
	_set_state(SIDESTEP_DODGE)
	intangivel = -1


func _init_air_dodge() -> void:
	if cs == ATTACKING:
		_force_end_attack()
	eventos.append({"t": "som", "id": "brawl_dodge", "lutador": indice})
	_finish("m_midAirJumpConstantTime")
	_set_state(AIR_DODGE)


func _init_roll(direita: bool) -> void:  # Character.initRoll: rolar ao levantar
	eventos.append({"t": "som", "id": "roll_brawl", "lutador": indice})
	face = -1 if direita else 1
	_roll_timer = maxi(1, int(_st("getup_roll_delay", 0.0)))
	_set_state(ROLL)


func _rolar(velocidade: float, decaimento: float, inverte: bool) -> void:
	_attach_to_ground()
	_roll_timer -= 1
	if _roll_timer == 0:
		vel.x = -velocidade if face > 0 else velocidade
		if inverte:
			vel.x *= -1.0
		_current_roll_speed = vel.x
	elif _roll_timer < 0:
		vel.x = _current_roll_speed * decaimento
		_current_roll_speed = round(vel.x * 10.0) / 10.0
		if absf(_current_roll_speed) < 0.5:
			vel.x = 0.0


func _m_char_roll() -> void:
	var espera := int(lit.get("borda_espera", 4))
	if cs == LEDGE_HANG and bool(_pressed["SHIELD"]) and _tempo("m_ledgeHangTimer") > espera:
		_reset("m_ledgeHangTimer")
		_roll_timer = maxi(1, int(_st("climb_roll_delay", 0.0)))
		_subir_da_borda(4.0, 10)
		_set_state(LEDGE_ROLL)
	elif cs == LEDGE_HANG and ((face > 0 and bool(_pressed["RIGHT"])) or (face < 0 and bool(_pressed["LEFT"]))) \
			and _tempo("m_ledgeHangTimer") > espera:
		_reset("m_ledgeHangTimer")
		_subir_da_borda(4.0, 10)
		_set_state(LEDGE_CLIMB)
	elif no_chao and cs == CRASH_LAND and bool(_pressed["RIGHT"]) != bool(_pressed["LEFT"]) and _completo("m_crashTimer"):
		_init_roll(bool(_pressed["RIGHT"]))
	elif (cs == LEDGE_ROLL or cs == ROLL) and not _hitstun_ou_paralisia():
		_rolar(_st("roll_speed"), _st("roll_decay", 0.65), cs == ROLL)
	elif cs == TECH_ROLL and not _hitstun_ou_paralisia():
		_rolar(_st("roll_speed"), _st("roll_decay", 0.65), true)
	elif cs == DODGE_ROLL and not _hitstun_ou_paralisia():
		_attach_to_ground()
		_roll_timer -= 1
		if _roll_timer == 0:
			vel.x = -_st("dodgeSpeed") if face > 0 else _st("dodgeSpeed")
			_current_roll_speed = vel.x
		else:
			var dec := _st("dodgeDecel")
			if dec > 0.0:
				_current_roll_speed *= dec
			elif dec < 0.0 and _current_roll_speed != 0.0:
				var l2 := -dec if _current_roll_speed < 0.0 else dec
				var antes := _current_roll_speed
				_current_roll_speed += l2
				if (_current_roll_speed < 0.0 and antes > 0.0) or (_current_roll_speed > 0.0 and antes < 0.0):
					_current_roll_speed = 0.0
			vel.x = _current_roll_speed
			_current_roll_speed = round(vel.x * 10.0) / 10.0
			if absf(_current_roll_speed) < 0.5:
				vel.x = 0.0


# m_charRoll / checkTimers (borda): anda para dentro do palco até o terreno, desce 5 e gruda no chão
func _subir_da_borda(primeiro: float, maximo: int) -> void:
	var lado := 1.0 if face > 0 else -1.0
	pos.x += primeiro * lado
	pos.y += 5.0
	var n := 0
	while not _terreno_em(pos.x, pos.y) and n < maximo:
		pos.x += lado
		n += 1
	if n >= maximo:
		pos.x -= n * lado
	_ledge = {}
	intangivel = 0
	no_chao = true
	_plataforma = _chao_em(pos.x, pos.y)
	if _plataforma.is_empty():
		_plataforma = _terreno_info(pos.x, pos.y)
	_attach_to_ground()


# --- tech: Character.m_checkTeching / performGroundTech ---------------------------------------------------

func _m_check_teching() -> void:
	var apertou := bool(_pressed["SHIELD"])
	if _can_tech:
		if _tech_ready:
			var tinha := _completo("m_techTimer")
			_tick("m_techTimer")
			if _completo("m_techTimer") and tinha:
				_tech_ready = false
			elif _tech_let_go and apertou:
				_tech_ready = false
				_can_tech = false
				_reset("m_techDelay")
				_tech_let_go = false
			if _tech_ready and not apertou:
				_tech_let_go = true
		elif _completo("m_techDelay"):
			if _tech_let_go and apertou:
				_tech_let_go = false
				_tech_ready = true
				_reset("m_techTimer")
				_reset("m_techDelay")
			elif not apertou:
				_tech_let_go = true
		else:
			_tick("m_techDelay")
	else:
		_tick("m_techDelay")
		if _completo("m_techDelay"):
			_can_tech = true
			_reset("m_techDelay")


func _perform_ground_tech() -> void:
	vel = Vector2.ZERO
	vel_kb = Vector2(vel_kb.x * 0.5, 0.0)
	_can_tech = false
	_tech_ready = false
	_reset("m_techTimer")
	_reset("m_techDelay")
	hitlag = -1
	_reset("m_justTechedTimer")
	eventos.append({"t": "som", "id": "tech_sfx", "lutador": indice})
	eventos.append({"t": "efeito", "id": "tech_effect", "pos": pos, "face": face, "escala": 1.0, "lutador": indice})
	if bool(_held["RIGHT"]) != bool(_held["LEFT"]):
		face = -1 if bool(_held["RIGHT"]) else 1
		_roll_timer = maxi(1, int(_st("tech_roll_delay", 0.0)))
		_set_state(TECH_ROLL)
	else:
		_set_state(TECH_GROUND)


# --- agarrões: Character.m_charGrab / initGrab / reactionGrab / grabRelease / Struggle --------------------------

func _m_char_grab() -> void:
	if (cs == SHIELDING and (bool(_pressed["BUTTON2"]) or bool(_pressed["GRAB"])) and _completo("m_shieldDelayTimer")) \
			or (bool(_pressed["GRAB"]) and no_chao and _livre() and not _landing_skidding_chambering()):
		_init_grab()
		return
	if cs != GRABBING:
		return
	if agarrando == null:
		return
	# segurando: o agarrado se debate, o tempo acaba ou o agarrador arremessa
	_grab_timer -= 1.0
	_grab_timer -= agarrando._struggle(4)
	if agarrando.cs != CAUGHT:
		agarrando = null
		_set_state(IDLE)
		return
	if _grab_timer <= 0.0:
		soltar_agarrado(true)
		return
	var esq := bool(_pressed["LEFT"])
	var dir := bool(_pressed["RIGHT"])
	if esq != dir:
		_arremessar("throw_forward" if (dir and face > 0) or (esq and face < 0) else "throw_back")
	elif bool(_pressed["DOWN"]):
		_arremessar("throw_down")
	elif bool(_pressed["UP"]):
		_arremessar("throw_up")
	elif bool(_pressed["BUTTON2"]) or bool(_pressed["GRAB"]):
		if (_linha.get("rotulos", {}) as Dictionary).has("attack"):
			_atk["id"] = _novo_uid()
			_ir_para("attack", 0)


func _init_grab() -> void:  # Character.initGrab
	var antes := cs
	if cs == DASH and vel.x != 0.0:
		var m := _st("max_xSpeed")
		vel.x = m if vel.x > 0.0 else -m
	if cs == ATTACKING:
		_force_end_attack()
	_buffer = {}
	_atk = {"frame": "grab", "id": _novo_uid(), "tipo": 1}
	golpe_atual = ""
	_set_state(GRABBING)
	if antes == SHIELDING:
		_deactivate_shield()
	if antes in [DASH, TURN, RUN] and (_linha.get("rotulos", {}) as Dictionary).has("dashgrab"):
		_ir_para("dashgrab", 0)
	_running_speed_level = false
	if antes == TURN:
		face = -face
	elif antes in [DASH, RUN, IDLE, WALK]:
		if bool(_held["RIGHT"]):
			face = 1
		elif bool(_held["LEFT"]):
			face = -1


## Caixas que agarram no quadro atual (grabBox; no estagiário, a mão do soco do agarrão).
func caixas_agarre() -> Array:
	if agarrando != null:
		return []
	if cs == ATTACKING:
		var cxa := caixas_do_quadro()
		return [_ret_no_mundo(cxa["agarre"])] if cxa.has("agarre") else []
	if cs != GRABBING:
		return []
	var cx := caixas_do_quadro()
	var out := []
	if cx.has("agarre"):
		out.append(_ret_no_mundo(cx["agarre"]))
	elif _sem_script():
		for nome in (cx.get("atk", {}) as Dictionary):
			out.append(_ret_no_mundo(cx["atk"][nome]))
	return out


## Character.reactionGrab: prende a vítima.
func prender(v) -> bool:
	if agarrando != null or v.cs in [CAUGHT, INJURED, FLYING, LEDGE_HANG, DEAD] or v.intangivel != 0 or v.invencivel != 0:
		return false
	eventos.append({"t": "som", "id": "grab", "lutador": indice})
	agarrando = v
	_grab_timer = (90.0 + v.dano * 1.7) / 2.0  # Utils.calculateGrabLength
	_pummel_timer = _grab_timer / 13.0 * 3.0  # Utils.calculatePummelTime
	v._ser_preso(self)
	if cs == ATTACKING:
		_disparar("CHAR_GRAB")  # o especial que agarra (Flame Choke, Dark Dive) segue pelo script
		return true
	if (_linha.get("rotulos", {}) as Dictionary).has("grabbed"):
		_ir_para("grabbed", 0)
	elif _tem_rotulo("grab_hold"):
		_tocar("grab_hold")
	return true


func _ser_preso(quem) -> void:
	if cs == ATTACKING:
		_force_end_attack()
	agarrado_por = quem
	face = -quem.face
	vel = Vector2.ZERO
	vel_kb = Vector2.ZERO
	_ledge = {}
	_set_state(CAUGHT)


## Onde o agarrado fica: o touchBox do quadro (no estagiário, o touchBox do Mario no quadro "grabbed").
func ponto_de_agarre() -> Vector2:
	var t = caixas_do_quadro().get("toque")
	if not (t is Array):
		t = dados.get("toque_agarre")
	if t is Array:
		var r := _ret_no_mundo(t)
		return Vector2(r.get_center().x, pos.y)
	return pos + Vector2(_st("width") * face, 0.0)


func _arremessar(rotulo: String) -> void:
	if not _tem_rotulo(rotulo):
		return
	var v = agarrando
	_attack(rotulo, 1)
	agarrando = v


## Character.grabRelease: os dois se soltam e se empurram.
func soltar_agarrado(empurra: bool) -> void:
	var v = agarrando
	agarrando = null
	if v != null and v.cs == CAUGHT:
		v.agarrado_por = null
		v._set_state(IDLE)
		if empurra:
			v._empurrar_ao_soltar(-v.face)
	if empurra:
		_empurrar_ao_soltar(face)
	elif cs == GRABBING:
		_set_state(IDLE)


func _empurrar_ao_soltar(lado: int) -> void:
	_set_state(IDLE)
	var g := SSF2Motor.ataque_completo({"damage": 0, "direction": 0, "isForward": lado < 0, "power": 7, "weightKB": 40,
		"kbConstant": 60, "reversableAngle": false, "hasEffect": false, "attackRatio": 1.0 / _st("damageRatio", 1.0),
		"xloc": pos.x + 5.0 * lado, "yloc": pos.y, "staleMultiplier": 1.0})
	receber_golpe(g, null)


## O arremesso acerta quem está agarrado: devolve as caixas do golpe se o arremesso está ativo agora (no
## estagiário sem caixa, o meio da animação).
func golpe_de_arremesso() -> Array:
	if cs != ATTACKING or not golpe_atual.begins_with("throw_") or agarrando == null:
		return []
	var cx := caixas_ataque()
	if not cx.is_empty():
		return cx
	if _sem_script() and quadro == int(int(_linha.get("quadros", 1)) / 2):
		var d: Dictionary = _atk.get("dados", {})
		var cfg: Dictionary = (dados.get("golpes", {}) as Dictionary).get(golpe_atual, {})
		var base: Dictionary = (d.get("attackBoxes", {}) as Dictionary).get(String(cfg.get("caixa", "attackBox")), {})
		if not base.is_empty():
			var g := SSF2Motor.ataque_completo(base)
			g["staleMultiplier"] = float(_atk.get("stale", 1.05))
			g["isForward"] = bool(_atk.get("is_forward", true))
			g["xloc"] = pos.x
			g["yloc"] = pos.y
			g["isThrow"] = true
			return [{"rect": Rect2(pos, Vector2.ONE), "caixa": String(cfg.get("caixa", "attackBox")), "dados": g}]
	return []



# --- KO e renascer: Character.killCharacter / loseLife / m_checkRevival ---------------------------------------

## Character.killCharacter + loseLife: some, perde uma vida e (se ainda tem) renasce em `ponto` depois do
## m_respawnDelay.
func ko(ponto: Vector2) -> void:
	if agarrando != null:
		soltar_agarrado(false)
	if agarrado_por != null and agarrado_por.agarrando == self:
		agarrado_por.agarrando = null
	agarrado_por = null
	vidas -= 1
	vel = Vector2.ZERO
	vel_kb = Vector2.ZERO
	hitlag = 0
	hitstun = 0
	_congelado = false
	golpe_atual = ""
	_atk = {}
	visivel = false
	_ponto_renascer = ponto
	_respawn_t = 0
	_som_do_personagem("dead")
	_set_state(DEAD)
	_atualizar_publicos()


## m_respawnDelay.MaxTime: os passos entre o KO e o renascimento.
func atraso_de_renascer() -> int:
	return int(_timer("m_respawnDelay")[1])


func _passo_fora_da_luta(entrada: Dictionary) -> void:
	if cs == DEAD:
		if vidas <= 0:
			return
		_respawn_t += 1
		if _respawn_t >= _timer("m_respawnDelay")[1]:
			_renascer()
		return
	# REVIVAL: na plataforma de renascer até apertar alguma tecla (ou o tempo do m_revivalTimer acabar)
	_ler_controles(entrada)
	_revival_t += 1
	_preperform()
	var apertou := false
	for k in ["LEFT", "RIGHT", "UP", "DOWN", "JUMP", "BUTTON1", "BUTTON2", "SHIELD", "GRAB"]:
		apertou = apertou or bool(_held[k])
	if (apertou and _revival_t > 2) or _revival_t >= 120:
		invencivel = _timer("m_revivalInvincibility")[1]
		no_chao = false
		_set_state(JUMP_FALLING)


func _renascer() -> void:  # Character.reset + REVIVAL no ponto de renascer do palco
	pos = _ponto_renascer
	pos_antes = pos
	dano = 0.0
	escudo_hp = 100.0
	fila_stale = SSF2Motor.fila_nova()
	_jump_count = 0
	visivel = true
	_revival_t = 0
	invencivel = 9999
	no_chao = false
	face = 1 if _ponto_renascer.x < 640.0 else -1
	_set_state(REVIVAL)
	eventos.append({"t": "renasce", "lutador": indice})


## Entrada da partida (no pronto): o lutador toca a "entrance" (o estagiário cai do alto até o chão).
func entrar() -> void:
	_set_state(ENTRANCE)
	_tocar("entrance", true)
