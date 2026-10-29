extends RefCounted
## Fórmulas do motor do Super Smash Flash 2 (`data/run`), portadas da desmontagem AVM2 — ver
## docs/ssf2/motor.md (método de origem, tamanho e SHA-256 do bytecode). Unidades do SSF2: pixels
## da tela nativa 640×360 e passos de 1/30 s. As constantes vêm de assets/rea/ssf2/luta/motor.json,
## gerado por tools/ssf2/luta_motor.py a partir do próprio motor.

const FRAMERATE := 30
const LARGURA := 640
const ALTURA := 360
const VELOCITY_SCALE := 3.488
const WEIGHT2_BASE := 0.051
const MOTOR_JSON := "res://assets/rea/ssf2/luta/motor.json"

static var _motor: Dictionary = {}


static func dados() -> Dictionary:
	if _motor.is_empty():
		var txt := FileAccess.get_file_as_string(MOTOR_JSON)
		var d = JSON.parse_string(txt)
		if d is Dictionary:
			_motor = d
		else:
			push_error("SSF2: motor.json ausente ou inválido")
	return _motor


# Utils.calculateKnockback(KBConstant, Power, WeightKB, …): no SSF2 o KBConstant é o crescimento e o Power o
# recuo base (Character.takeDamage passa nessa ordem)
static func knockback(kb_constant: float, power: float, wdsk: float, dano_ataque: float, dano_vitima: float, peso: float,
		carregado: bool, razao_dano: float, razao_ataque: float) -> float:
	var victim_kb_mult := 1.0
	var a := dano_ataque
	if a > 999.0:
		a = 999.0
	var r: float
	if wdsk != 0.0:
		if power <= 0.0:
			power = power * -1.0
		r = ((wdsk * 10.0 * 0.05 + 1.0) * victim_kb_mult * 1.4 * (200.0 / (peso + 100.0)) + 18.0) * (kb_constant * 0.01) + power
	else:
		r = (((dano_vitima + a) * 0.1 + a * (dano_vitima + a) * 0.05) * victim_kb_mult * 1.4 * (200.0 / (peso + 100.0)) \
			+ 18.0) * (kb_constant * 0.01) + power
	if carregado:
		r *= 1.2
	r *= razao_dano
	r *= razao_ataque
	return r


# Utils.calculateHitStun (congelamento no impacto; Character.takeDamage passa o dano aplicado)
static func hitstun(hit_stun: float, dano: float, eletrico: bool, agachado: bool) -> int:
	if hit_stun >= 0.0:
		return ceili(hit_stun)
	var e := 1.5 if eletrico else 1.0
	var cc := 2.0 / 3.0 if agachado else 1.0
	return ceili(cc * (floorf(e * (dano / 3.0 + 3.0)) / 2.0) * (-1.0 * hit_stun) + 0.5)


# Utils.calculateHitlag (m_hitLag; Character.calculateHitLag passa o recuo)
static func hitlag(recuo: float, hit_lag: float) -> int:
	var base := floorf(recuo * 0.4 * (float(FRAMERATE) / 60.0))
	if hit_lag < 0.0:
		return ceili(base * -hit_lag)
	return roundi(hit_lag)


# Utils.calculateVelocity
static func velocidade(kb: float) -> float:
	return kb * 0.03 * VELOCITY_SCALE


# Utils.calculateKnockbackFromVelocity
static func kb_da_velocidade(v: float) -> float:
	return v / (0.03 * VELOCITY_SCALE)


# Utils.calculateCamShake
static func tremor(dano: float, power: float, kb_constant: float) -> int:
	var x := kb_constant if power > 0.0 else 1.0
	return floori((floorf(0.25 * dano + 0.75 * (0.001 * absf(power) * x) - 5.0) + 3.0) / 2.0)


# Utils.calculateChargeDamage (SizeStatus 0, IgnoreChargeDamage falso)
static func dano_carregado(dano: float, tempo: float, tempo_max: float, mult: float) -> float:
	if tempo_max > 0.0:
		return dano * ((1.0 + tempo / tempo_max * 0.4) * mult)
	return dano


# Utils.calculateSelfHitStun (Character.handleHit passa o dano carregado)
static func hitstun_proprio(self_hit_stun: float, dano: float) -> int:
	if self_hit_stun >= 0.0:
		return ceili(self_hit_stun)
	return floori(-self_hit_stun * ((dano / 3.0 + 3.0) / 2.0))


static func fila_nova() -> Array:
	var f: Array = []
	f.resize(9)
	return f


# Character.queueMove
static func enfileirar(fila: Array, golpe: String) -> void:
	for i in range(fila.size() - 1, 0, -1):
		fila[i] = fila[i - 1]
	fila[0] = golpe


# Character.totalMoveDecay
static func fator_stale(fila: Array, golpe: String) -> float:
	var vals: Array = dados().get("fila_stale", [])
	var soma := 0.0
	for i in mini(fila.size(), vals.size()):
		if fila[i] != null and String(fila[i]) == golpe:
			soma += float(vals[i])
	if soma == 0.0:
		return float(dados().get("stale_novo", 1.05))
	return 1.0 - soma


## Caixa de golpe com os valores-padrão do AttackDamage.<init> por baixo.
static func ataque_completo(caixa: Dictionary) -> Dictionary:
	var a: Dictionary = (dados().get("ataque_padrao", {}) as Dictionary).duplicate()
	a.merge(caixa, true)
	return a
