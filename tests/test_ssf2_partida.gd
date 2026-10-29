extends SceneTree

# Golpes e acertos como no Character do SSF2 (Attack, takeDamage, handleHit): jab do Ganondorf no estagiário
# com os números exatos, stale moves, uma vez por golpe (e o refreshRate do Mach Tornado), smash carregado,
# atraso de comando, eventos e cancelamentos. Partida em fase "luta" direto.

const Dados := preload("res://scripts/ssf2/ssf2_dados.gd")
const Motor := preload("res://scripts/ssf2/ssf2_motor.gd")
const Partida := preload("res://scripts/ssf2/ssf2_partida.gd")

const X0 := 470.0

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for secao in ["_jab_do_ganondorf", "_stale", "_uma_vez_por_golpe", "_smash_carregado", "_atraso_de_comando",
			"_eventos", "_cancelamento"]:
		if call(secao) != true:
			expect(false, "seção %s não terminou (erro de script?)" % secao)
	if falhas > 0:
		push_error("SSF2_PARTIDA falhou: %d" % falhas)
		quit(1)
		return
	print("SSF2_PARTIDA ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)


func _e(campos: Dictionary = {}) -> Dictionary:
	var e: Dictionary = Dados.entrada_vazia()
	for k in campos:
		e[k] = campos[k]
	return e


func _chao(x: float) -> float:
	return float(Dados.palco().chao_sob(x, 400.0, 2000.0, false).get("y", NAN))


## Partida com o estagiário (0) em X0 olhando para a direita e o adversário (1) a `dx` dele, olhando para ele.
func _partida(adversario: String, dx: float):
	var p = Partida.new(Dados.palco(), ["estagiario", adversario], 2)
	p.fase = "luta"
	p.lutadores[0].posicionar(Vector2(X0, _chao(X0)))
	p.lutadores[0].face = 1
	p.lutadores[1].posicionar(Vector2(X0 + dx, _chao(X0 + dx)))
	p.lutadores[1].face = -1
	return p


## Distância em que a caixa `caixa` do quadro `q` do golpe `rotulo` do lutador cobre o centro do estagiário.
func _distancia(id: String, rotulo: String, q: int, caixa: String) -> float:
	var r: Array = Dados.lutador(id).animacoes[rotulo].caixas[q].atk[caixa]
	return float(r[0]) + float(r[2]) * 0.5


func _acerto(p) -> Dictionary:
	for ev in p.eventos:
		if String(ev.get("t", "")) == "acerto":
			return ev
	return {}


func _jab_do_ganondorf() -> bool:
	var p = _partida("ganondorf", _distancia("ganondorf", "a", 2, "attackBox"))
	var e = p.lutadores[0]
	var g = p.lutadores[1]
	var ac := {}
	var eventos := []
	for i in 10:
		p.passo([_e(), _e({"ataque_p": i == 0})])
		if ac.is_empty():
			ac = _acerto(p)
			if not ac.is_empty():
				eventos = p.eventos.duplicate()
				break
	expect(not ac.is_empty(), "o jab do Ganondorf acerta")
	var caixa: Dictionary = Motor.ataque_completo(Dados.lutador("ganondorf").ataques.a.attackBoxes.attackBox)
	# Character.takeDamage: calculateKnockback(KBConstant, Power, WeightKB, carga sem stale, % antes, Weight1, carregando,
	# DamageRatio, AttackRatio); dano aplicado = carga × staleMultiplier; congelamento = calculateHitStun(HitStun, dano
	# aplicado, shock, agachado); m_hitLag = calculateHitLag(recuo, HitLag)
	var kb := Motor.knockback(float(caixa.kbConstant), float(caixa.power), float(caixa.weightKB), 11.0, 0.0,
		float(Dados.lutador("estagiario").stats.weight1), false, 1.0, float(caixa.attackRatio))
	expect(absf(e.dano - 11.55) < 0.0001, "dano 11 × 1,05 = 11,55 (deu %.4f)" % e.dano)
	expect(absf(float(ac.get("kb", 0)) - kb) < 0.0001, "recuo %.4f (esperado %.4f)" % [float(ac.get("kb", 0)), kb])
	expect(absf(float(ac.get("velocidade", 0)) - Motor.velocidade(kb)) < 0.0001, "velocidade do recuo")
	expect(absf(float(ac.get("angulo", 0)) - 140.0) < 0.0001, "40° para a frente do Ganondorf (que olha para a esquerda) = 140° (deu %.2f)" % float(ac.get("angulo", 0)))
	expect(int(ac.get("hitstun", -1)) == Motor.hitstun(-1.0, 11.55, true, false),
		"congelamento da vítima = calculateHitStun(-1, 11,55, shock) (deu %d)" % int(ac.get("hitstun", -1)))
	expect(int(ac.get("hitlag", -1)) == Motor.hitlag(kb, -1.1), "m_hitLag = calculateHitlag(recuo, −1,1) (deu %d)" % int(ac.get("hitlag", -1)))
	expect(g.hitstun == Motor.hitstun_proprio(-1.0, 11.0), "congelamento do Ganondorf = calculateSelfHitStun(−1, 11) (deu %d)" % g.hitstun)
	expect(e.vel_kb.x < 0.0 and e.vel_kb.y < 0.0, "o estagiário sai para a esquerda e para cima")
	var tem := {}
	for ev in eventos:
		tem[String(ev.t) + ":" + String(ev.get("id", ""))] = true
	expect(tem.has("efeito:effect_elechit_light"), "efeito elétrico do jab")
	expect(tem.has("som:brawl_zap_m"), "som do jab")
	return true


func _ate_livres(p, maximo: int = 120) -> void:
	for i in maximo:
		p.passo([_e(), _e()])
		if p.lutadores[0].estado == "parado" and p.lutadores[1].estado == "parado" and p.lutadores[0].no_chao:
			return


func _stale() -> bool:
	var dx := _distancia("ganondorf", "a", 2, "attackBox")
	var p = _partida("ganondorf", dx)
	for i in 10:
		p.passo([_e(), _e({"ataque_p": i == 0})])
	_ate_livres(p)
	var d1: float = p.lutadores[0].dano
	p.lutadores[0].posicionar(Vector2(X0, _chao(X0)))
	p.lutadores[1].posicionar(Vector2(X0 + dx, _chao(X0 + dx)))
	p.lutadores[1].face = -1
	for i in 10:
		p.passo([_e(), _e({"ataque_p": i == 0})])
	var d2: float = p.lutadores[0].dano - d1
	expect(absf(d2 - 9.9) < 0.0001, "o mesmo jab de novo soma 11 × 0,9 = 9,9 (deu %.4f)" % d2)
	return true


func _uma_vez_por_golpe() -> bool:
	var p = _partida("ganondorf", _distancia("ganondorf", "a", 2, "attackBox"))
	for i in 16:
		p.passo([_e(), _e({"ataque_p": i == 0})])
	expect(int(p.acertos[0].get("a", 0)) == 1, "o jab acerta uma vez só (acertou %d)" % int(p.acertos[0].get("a", 0)))
	var m = _partida("meta_knight", 18.0)
	for i in 40:
		m.passo([_e(), _e({"especial_p": i == 0, "especial": i < 30})])
	expect(int(m.acertos[0].get("b", 0)) > 1, "o Mach Tornado (refreshRate) acerta mais de uma vez (acertou %d)" % int(m.acertos[0].get("b", 0)))
	return true


func _smash_carregado() -> bool:
	var d: Dictionary = Dados.lutador("estagiario")
	var caixa: Dictionary = Motor.ataque_completo(d.ataques.a_forwardsmash.attackBoxes.attackBox)
	var maximo := int(d.ataques.a_forwardsmash.chargetime_max)
	var esperado := Motor.dano_carregado(float(caixa.damage), maximo, maximo, float(caixa.charge_damageMultiplier)) * 1.05
	var q := 0
	var cx: Array = d.animacoes.a_forwardsmash.caixas
	for i in cx.size():
		if not (cx[i].atk as Dictionary).is_empty():
			q = i
			break
	var p = _partida("ganondorf", 0.0)
	var dx: float = float(cx[q].atk.attackBox[0]) + float(cx[q].atk.attackBox[2]) * 0.5
	p.lutadores[1].posicionar(Vector2(X0 + dx, _chao(X0 + dx)))
	p.lutadores[1].face = -1
	var ac := {}
	for i in maximo + 60:
		var segura := i <= maximo + 5
		p.passo([_e({"x": 1, "x_toque": i == 0, "smash": i == 0, "ataque_p": i == 0, "ataque": segura}), _e()])
		if ac.is_empty():
			ac = _acerto(p)
	expect(not ac.is_empty(), "o smash carregado acerta")
	expect(absf(float(ac.get("dano", 0)) - esperado) < 0.0001, "smash com carga máxima: %.4f (esperado %.4f)" % [float(ac.get("dano", 0)), esperado])
	expect(String(ac.get("golpe", "")) == "a_forwardsmash", "foi o smash lateral (%s)" % String(ac.get("golpe", "")))
	return true


func _atraso_de_comando() -> bool:
	var p = _partida("ganondorf", 200.0)
	p.passo([_e(), _e()])
	p.passo([_e({"ataque_p": true}), _e()])
	expect(p.lutadores[0].estado == "golpe", "o golpe começa no mesmo passo do aperto (estado %s)" % p.lutadores[0].estado)
	return true


func _eventos() -> bool:
	var p = _partida("ganondorf", _distancia("ganondorf", "a", 2, "attackBox"))
	var tipos := {}
	for i in 10:
		p.passo([_e(), _e({"ataque_p": i == 0})])
		for ev in p.eventos:
			tipos[String(ev.t)] = true
			if String(ev.t) == "acerto":
				expect(int(ev.atacante) == 1 and int(ev.vitima) == 0 and String(ev.golpe) == "a", "acerto: Ganondorf → estagiário, jab")
	for t in ["acerto", "efeito", "som"]:
		expect(tipos.has(t), "o jab emite '%s'" % t)
	# Character.takeDamage só treme a câmera com velocidade > 35, Power ≥ 1000 ou camShake da caixa: o jab não treme
	expect(not tipos.has("tremor"), "o jab não treme a câmera")
	return true


func _cancelamento() -> bool:
	# correndo, o pulo cancela a corrida no mesmo passo
	var p = _partida("ganondorf", 300.0)
	var e = p.lutadores[0]
	e.posicionar(Vector2(400.0, _chao(400.0)))
	var seq := [_e({"x": 1}), _e({"x": 1}), _e(), _e(), _e({"x": 1})]
	for i in 12:
		p.passo([seq[i] if i < seq.size() else _e({"x": 1}), _e()])
	expect(e.estado == "correndo", "correndo antes do pulo (%s)" % e.estado)
	p.passo([_e({"x": 1, "pulo": true, "pulo_p": true}), _e()])
	expect(e.estado == "pulo_prep", "o pulo sai da corrida no mesmo passo (%s)" % e.estado)
	# no agachamento do pulo, o ataque vira aéreo assim que sai do chão
	p.passo([_e({"x": 1, "pulo": true, "ataque_p": true}), _e()])
	var aereo := false
	for i in 4:
		p.passo([_e({"x": 1, "pulo": true}), _e()])
		if e.estado == "golpe" and String(e.golpe_atual).begins_with("a_air"):
			aereo = true
	expect(aereo, "ataque no agachamento do pulo sai como aéreo (golpe %s, estado %s)" % [String(e.golpe_atual), e.estado])
	return true
