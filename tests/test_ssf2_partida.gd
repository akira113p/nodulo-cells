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
			"_eventos", "_cancelamento", "_escudo", "_escudo_quebra", "_prioridade_escudo", "_esquivas", "_agarrao",
			"_levantar", "_borda_acoes", "_fases", "_ko_e_renascer", "_fim_da_partida", "_empate_vai_para_o_estagiario"]:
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


# --- Task 8: escudo, esquivas, agarrões, borda e levantar --------------------------------------------------

func _escudo() -> bool:
	var p = _partida("ganondorf", _distancia("ganondorf", "a", 2, "attackBox"))
	var e = p.lutadores[0]
	for i in 3:
		p.passo([_e({"escudo": true, "escudo_p": i == 0}), _e()])
	expect(e.estado == "escudo", "escudo erguido (%s)" % e.estado)
	var antes: float = e.escudo_hp
	var teve := {}
	for i in 10:
		p.passo([_e({"escudo": true}), _e({"ataque_p": i == 0})])
		for ev in p.eventos:
			if String(ev.t) == "escudo":
				teve = ev
	# Character.takeShieldDamage: o escudo perde dano × stale × 0,7 × 2 (mais o desgaste de segurar)
	var golpe := 11.0 * 1.05 * 0.7 * 2.0
	expect(e.dano == 0.0, "o escudo segura o golpe (dano %.2f)" % e.dano)
	expect(antes - e.escudo_hp >= golpe - 0.01 and antes - e.escudo_hp <= golpe + 1.12 * 10 + 0.01,
		"o escudo perde %.2f do golpe (perdeu %.2f)" % [golpe, antes - e.escudo_hp])
	expect(not teve.is_empty() and int(teve.get("lutador", -1)) == 0 and not bool(teve.get("quebrou", true)), "evento escudo")
	var baixo: float = e.escudo_hp
	for i in 30:
		p.passo([_e(), _e()])
	expect(e.escudo_hp > baixo, "solto, o escudo volta a crescer (%.2f → %.2f)" % [baixo, e.escudo_hp])
	return true


func _escudo_quebra() -> bool:
	var p = _partida("ganondorf", _distancia("ganondorf", "a", 2, "attackBox"))
	var e = p.lutadores[0]
	for i in 3:
		p.passo([_e({"escudo": true, "escudo_p": i == 0}), _e()])
	e.escudo_hp = 5.0
	var quebrou := false
	var tonto := false
	for i in 200:
		p.passo([_e({"escudo": true}), _e({"ataque_p": i == 0})])
		for ev in p.eventos:
			if String(ev.t) == "escudo" and bool(ev.get("quebrou", false)):
				quebrou = true
		if e.estado == "atordoado" and e.anim == "dizzy":
			tonto = true
			break
	expect(quebrou, "o escudo quebra (evento com quebrou)")
	expect(tonto, "escudo quebrado deixa o lutador tonto, animação dizzy (%s, %s)" % [e.estado, e.anim])
	return true


func _prioridade_escudo() -> bool:
	# Review Focus 1: no escudo, o pulo sai do escudo e o golpe agarra
	var p = _partida("ganondorf", 300.0)
	var e = p.lutadores[0]
	for i in 8:
		p.passo([_e({"escudo": true, "escudo_p": i == 0}), _e()])
	p.passo([_e({"escudo": true, "pulo": true, "pulo_p": true}), _e()])
	expect(e.estado == "pulo_prep", "escudo + pulo pula (%s)" % e.estado)
	var q = _partida("ganondorf", 300.0)
	var f = q.lutadores[0]
	for i in 8:
		q.passo([_e({"escudo": true, "escudo_p": i == 0}), _e()])
	q.passo([_e({"escudo": true, "ataque_p": true}), _e()])
	expect(f.estado == "agarrando", "escudo + golpe agarra (%s)" % f.estado)
	return true


func _esquivas() -> bool:
	# rolamento: anda para o lado e, nos quadros intangíveis (setIntangibility do script), o jab não acerta
	var dx := _distancia("ganondorf", "a", 2, "attackBox")
	var p = _partida("ganondorf", dx)
	var e = p.lutadores[0]
	var x0: float = e.pos.x
	for i in 4:
		p.passo([_e({"escudo": true, "escudo_p": i == 0}), _e()])
	var intangivel := false
	for i in 20:
		p.passo([_e({"escudo": true, "x": -1, "x_toque": i == 0}), _e({"ataque_p": i == 1})])
		if e.estado == "rolando" and not e.pode_ser_atingido():
			intangivel = true
	expect(intangivel, "o rolamento tem quadros intangíveis")
	expect(e.dano == 0.0, "o jab passa pelo rolamento (dano %.2f)" % e.dano)
	expect(e.pos.x < x0 - 10.0, "o rolamento anda para o lado (%.1f → %.1f)" % [x0, e.pos.x])
	# esquiva aérea: no ar, escudo → esquiva com quadros intangíveis
	var a = _partida("ganondorf", 300.0)
	var b = a.lutadores[0]
	b.posicionar(Vector2(X0, 250.0))
	for i in 4:  # m_justTechedTimer (3 quadros) começa incompleto no Character.<init>
		a.passo([_e(), _e()])
	a.passo([_e({"escudo": true, "escudo_p": true}), _e()])
	var intang_ar := false
	for i in 12:
		a.passo([_e({"escudo": true}), _e()])
		if b.estado == "esquiva_ar" and not b.pode_ser_atingido():
			intang_ar = true
	expect(intang_ar, "esquiva aérea com quadros intangíveis")
	return true


func _agarrao() -> bool:
	var p = _partida("meta_knight", 20.0)
	var e = p.lutadores[0]
	var m = p.lutadores[1]
	var pegou := false
	for i in 12:
		p.passo([_e({"agarrar_p": i == 0}), _e()])
		if e.estado == "agarrando" and m.estado == "agarrado":
			pegou = true
			break
	expect(pegou, "o estagiário agarra o Meta Knight (%s / %s)" % [e.estado, m.estado])
	var d: Dictionary = Dados.lutador("estagiario")
	var g: Dictionary = d.golpes.throw_forward
	var caixa: Dictionary = Motor.ataque_completo(d.ataques[g.ataque].attackBoxes[g.caixa])
	var esperado := float(caixa.damage) * 1.05
	for i in 40:
		p.passo([_e({"x": 1, "x_toque": i == 0}), _e()])
		if m.dano > 0.0:
			break
	expect(absf(m.dano - esperado) < 0.0001, "arremesso para a frente: dano %.4f (esperado %.4f)" % [m.dano, esperado])
	expect(m.vel_kb.length() > 0.0 and m.estado in ["atingido", "voando"], "o arremesso lança (%s, %s)" % [m.estado, str(m.vel_kb)])
	return true


func _levantar() -> bool:
	# lançado a 80% para cima, cai em tombo no chão e levanta com cima
	var p = _partida("ganondorf", 300.0)
	var e = p.lutadores[0]
	e.dano = 80.0
	var golpe := Motor.ataque_completo({"damage": 10, "direction": 80, "power": 30, "kbConstant": 100, "hitLag": -1})
	golpe["xloc"] = e.pos.x - 10.0
	golpe["yloc"] = e.pos.y
	e.receber_golpe(golpe, null)
	var visto := {}
	for i in 200:
		var cima := visto.has("no_chao") and not visto.has("levantando")
		p.passo([_e({"y": -1 if cima else 0, "y_toque": cima}), _e()])
		visto[e.estado] = true
		if visto.has("levantando") and e.estado == "parado":
			break
	expect(visto.has("voando") or visto.has("caindo"), "lançado em tombo")
	expect(visto.has("no_chao"), "cai deitado no chão")
	expect(visto.has("levantando"), "levanta com cima")
	expect(e.estado == "parado" and e.no_chao, "termina em pé (%s)" % e.estado)
	return true


func _pendurar(p) -> Object:
	var e = p.lutadores[0]
	var borda: Vector2 = Dados.palco().bordas[0].pos
	for i in 16:
		p.passo([_e(), _e()])
	e.posicionar(borda + Vector2(-14.0, -60.0))
	e.face = 1
	for i in 30:
		p.passo([_e(), _e()])
		if e.estado == "pendurado":
			break
	for i in 6:
		p.passo([_e(), _e()])
	return e


func _borda_acoes() -> bool:
	var borda: Vector2 = Dados.palco().bordas[0].pos
	var p = _partida("ganondorf", 300.0)
	var e = _pendurar(p)
	expect(e.estado == "pendurado", "pendurado na borda")
	p.passo([_e({"x": 1, "x_toque": true}), _e()])
	expect(e.estado == "subindo", "para o palco: sobe (%s)" % e.estado)
	for i in 40:
		p.passo([_e(), _e()])
		if e.estado == "parado":
			break
	expect(e.estado == "parado" and e.no_chao and e.pos.x > borda.x, "termina em pé no palco (%s, %s)" % [e.estado, str(e.pos)])
	var q = _partida("ganondorf", 300.0)
	var f = _pendurar(q)
	q.passo([_e({"escudo": true, "escudo_p": true}), _e()])
	expect(f.estado == "rolando_borda", "escudo na borda: rola para o palco (%s)" % f.estado)
	var r = _partida("ganondorf", 300.0)
	var h = _pendurar(r)
	r.passo([_e({"ataque_p": true}), _e()])
	expect(h.estado == "ataque_borda" and h.golpe_atual == "ledge_attack", "golpe na borda: ledge_attack (%s, %s)" % [h.estado, h.golpe_atual])
	var teve_caixa := false
	for i in 30:
		r.passo([_e(), _e()])
		if not h.caixas_ataque().is_empty():
			teve_caixa = true
	expect(teve_caixa, "o ledge_attack tem caixa de golpe")
	return true


# --- Task 10: partida completa — KO, renascer, vidas e fases ------------------------------------------------

func _fases() -> bool:
	var p = Partida.new(Dados.palco(), ["estagiario", "meta_knight"], 2)
	expect(p.fase == "pronto", "partida nova começa no pronto (%s)" % p.fase)
	var x0: float = p.lutadores[0].pos.x
	var fases := []
	var sons := {}
	for i in 160:
		p.passo([_e({"x": 1}), _e()])
		for ev in p.eventos:
			if String(ev.t) == "fase":
				fases.append(String(ev.fase))
			if String(ev.t) == "som":
				sons[String(ev.id)] = true
		if p.fase == "pronto":
			expect(absf(p.lutadores[0].pos.x - x0) < 0.01, "no pronto as entradas são ignoradas")
	expect(fases.has("vai") and fases.has("luta"), "fases vai e luta nos eventos (%s)" % str(fases))
	expect(fases.find("vai") < fases.find("luta"), "vai antes de luta")
	for s in ["narrator_countdown3", "narrator_countdown2", "narrator_countdown1", "narrator_go"]:
		expect(sons.has(s), "narrador: %s" % s)
	expect(p.lutadores[0].pos.x > x0 + 5.0, "na luta as entradas valem")
	return true


func _ko_e_renascer() -> bool:
	var p = _partida("meta_knight", 300.0)
	var e = p.lutadores[0]
	p.forcar_ko(0)
	var ko := {}
	var renasceu := false
	for i in 200:
		p.passo([_e(), _e()])
		for ev in p.eventos:
			if String(ev.t) == "ko" and int(ev.lutador) == 0:
				ko = ev
			if String(ev.t) == "renasce" and int(ev.lutador) == 0:
				renasceu = true
		if renasceu:
			break
	expect(not ko.is_empty() and String(ko.get("lado", "")) != "", "evento ko com lado (%s)" % str(ko))
	expect(e.vidas == 1, "perdeu uma vida (%d)" % e.vidas)
	expect(renasceu, "renasce")
	expect(e.pos.distance_to(Dados.palco().renascer["p1"]) < 0.5, "renasce no ponto do palco (%s)" % str(e.pos))
	expect(e.invencivel > 0, "renasce invencível")
	return true


func _fim_da_partida() -> bool:
	var p = _partida("meta_knight", 300.0)
	var fases := []
	for vez in 2:
		p.forcar_ko(1)
		for i in 240:
			p.passo([_e(), _e()])
			for ev in p.eventos:
				if String(ev.t) == "fase":
					fases.append(String(ev.fase))
			if p.fase != "luta" or (vez == 0 and p.lutadores[1].estado == "parado" and p.lutadores[1].vidas == 1):
				break
	for i in 200:
		p.passo([_e(), _e()])
		for ev in p.eventos:
			if String(ev.t) == "fase":
				fases.append(String(ev.fase))
		if p.fase == "fim":
			break
	expect(fases.has("game"), "segundo KO do chefe: GAME (%s)" % str(fases))
	expect(p.fase == "fim", "depois do GAME, fim (%s)" % p.fase)
	expect(p.vencedor == 0, "o estagiário vence (%d)" % p.vencedor)
	return true


func _empate_vai_para_o_estagiario() -> bool:
	# Review Focus 4: os dois saem na última vida no mesmo passo
	var p = _partida("ganondorf", 300.0)
	p.lutadores[0].vidas = 1
	p.lutadores[1].vidas = 1
	p.forcar_ko(0)
	p.forcar_ko(1)
	for i in 200:
		p.passo([_e(), _e()])
		if p.fase == "fim":
			break
	expect(p.fase == "fim", "a partida acaba (%s)" % p.fase)
	expect(p.vencedor == 0, "empate vai para o estagiário (%d)" % p.vencedor)
	return true
