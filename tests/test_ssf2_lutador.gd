extends SceneTree

# Movimento dos lutadores portado do Character do SSF2 (data/run): pulos no ar, queda e queda rápida,
# corrida pelo toque duplo, pulo curto, plataformas atravessáveis, sem atravessar o chão, borda e
# determinismo. Tudo no palco Desk (DAT66) com os números de cada lutador.

const Dados := preload("res://scripts/ssf2/ssf2_dados.gd")
const Lutador := preload("res://scripts/ssf2/ssf2_lutador.gd")

const X_LIVRE := 520.0  # tampo da mesa sem plataforma nem luminária em cima

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for secao in ["_pulos_no_ar", "_queda", "_corrida", "_pulo_curto", "_plataforma", "_sem_tunel", "_borda",
			"_determinismo", "_recuo_decai_depois_do_pulo", "_brilho_da_invencibilidade"]:
		if call(secao) != true:
			expect(false, "seção %s não terminou (erro de script?)" % secao)
	if falhas > 0:
		push_error("SSF2_LUTADOR falhou: %d" % falhas)
		quit(1)
		return
	print("SSF2_LUTADOR ok")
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


func _chao(x: float, y_de: float = 0.0) -> float:
	var c: Dictionary = Dados.palco().chao_sob(x, y_de, 2000.0, false)
	return float(c.get("y", NAN))


func _novo(id: String, pos: Vector2, face: int = 1):
	var l = Lutador.new(Dados.lutador(id), Dados.palco(), 0, face)
	l.posicionar(pos)
	return l


func _pulos_no_ar() -> bool:
	# do chão, um pulo; no ar, pulo a cada 8 passos: o MK pula 5 vezes no ar, o Ganondorf 1, o estagiário
	# o max_jump do Mario
	for id in ["meta_knight", "ganondorf", "estagiario"]:
		var d: Dictionary = Dados.lutador(id)
		var l = _novo(id, Vector2(X_LIVRE, _chao(X_LIVRE, 400.0)))
		expect(l.no_chao, "%s começa no chão" % id)
		var pulos := 0
		var antes: int = l.pulos_ar
		var saiu := false
		for i in 120:
			var aperta := i % 8 == 0
			l.passo(_e({"pulo": aperta, "pulo_p": aperta}))
			if not l.no_chao:
				saiu = true
			elif saiu:
				break
			if l.pulos_ar < antes and l.vel.y < 0.0:
				pulos += 1
			antes = l.pulos_ar
		expect(saiu, "%s saiu do chão" % id)
		expect(pulos == int(d.stats.max_jump), "%s: %d pulos no ar (esperado %d)" % [id, pulos, int(d.stats.max_jump)])
	return true


func _queda() -> bool:
	var d: Dictionary = Dados.lutador("ganondorf")
	var g = _novo("ganondorf", Vector2(X_LIVRE, 100.0))
	var maior := 0.0
	for i in 25:
		g.passo(_e())
		maior = maxf(maior, g.vel.y)
	expect(maior > 0.0 and maior <= float(d.stats.max_ySpeed) + 0.0001,
		"queda sem comando chega a %.2f (máximo %.2f)" % [maior, float(d.stats.max_ySpeed)])
	var r = _novo("ganondorf", Vector2(X_LIVRE, 100.0))
	r.passo(_e())
	expect(r.vel.y > 0.0, "depois do ápice está caindo")
	r.passo(_e({"y": 1, "y_toque": true}))
	expect(is_equal_approx(r.vel.y, float(d.stats.fastFallSpeed)),
		"queda rápida: vel.y %.2f (esperado %.2f)" % [r.vel.y, float(d.stats.fastFallSpeed)])
	return true


func _corrida() -> bool:
	var d: Dictionary = Dados.lutador("estagiario")
	var y := _chao(560.0, 400.0)
	# toque duplo para a esquerda: aperta, solta, aperta e segura
	var c = _novo("estagiario", Vector2(560.0, y), -1)
	var seq := [_e({"x": -1, "x_toque": true}), _e({"x": -1}), _e(), _e(), _e({"x": -1, "x_toque": true})]
	var correu := false
	var chegou := -1
	for i in 30:
		c.passo(seq[i] if i < seq.size() else _e({"x": -1}))
		if c.estado == "correndo":
			correu = true
		if chegou < 0 and absf(c.vel.x) >= float(d.stats.max_xSpeed) - 0.0001:
			chegou = i
	expect(correu, "toque duplo: correndo")
	expect(chegou >= 0, "toque duplo: |vel.x| chega a max_xSpeed em 30 passos")
	# segurando sem toque duplo: anda, sem passar de norm_xSpeed
	var a = _novo("estagiario", Vector2(560.0, y), -1)
	var maior := 0.0
	for i in 30:
		a.passo(_e({"x": -1, "x_toque": i == 0}))
		maior = maxf(maior, absf(a.vel.x))
	expect(maior > 0.0 and maior <= float(d.stats.norm_xSpeed) + 0.0001,
		"andando: |vel.x| máximo %.2f (norm_xSpeed %.2f)" % [maior, float(d.stats.norm_xSpeed)])
	return true


func _apice(segura: bool) -> float:
	var l = _novo("estagiario", Vector2(X_LIVRE, _chao(X_LIVRE, 400.0)))
	var menor: float = l.pos.y
	for i in 40:
		l.passo(_e({"pulo": i == 0 or segura, "pulo_p": i == 0}))
		menor = minf(menor, l.pos.y)
	return menor


func _pulo_curto() -> bool:
	var cheio := _apice(true)
	var curto := _apice(false)
	expect(curto > cheio + 10.0, "pulo curto (ápice y=%.1f) fica mais baixo que o cheio (y=%.1f)" % [curto, cheio])
	return true


func _toque_duplo_baixo(l) -> void:
	# o SSF2 atravessa a plataforma com dois toques para baixo (Character.checkDoubleTap(1))
	l.passo(_e({"y": 1, "y_toque": true}))
	l.passo(_e())
	l.passo(_e({"y": 1, "y_toque": true}))


func _plataforma() -> bool:
	var topo := 228.55  # platform_34 do Desk (x 664–892)
	var p = _novo("estagiario", Vector2(780.0, topo))
	p.passo(_e())
	expect(p.no_chao and absf(p.pos.y - topo) < 1.0, "parado na plataforma (y=%.2f)" % p.pos.y)
	_toque_duplo_baixo(p)
	var desceu := false
	for i in 7:
		p.passo(_e({"y": 1}))
		if p.pos.y > topo + 2.0:
			desceu = true
	expect(desceu, "dois toques para baixo atravessam a plataforma em 10 passos (y=%.2f)" % p.pos.y)
	var y := _chao(X_LIVRE, 400.0)
	var s = _novo("estagiario", Vector2(X_LIVRE, y))
	s.passo(_e())
	var y0: float = s.pos.y
	_toque_duplo_baixo(s)
	for i in 7:
		s.passo(_e({"y": 1}))
	expect(s.estado == "agachado", "no chão sólido a mesma entrada agacha (estado %s)" % s.estado)
	expect(absf(s.pos.y - y0) < 0.01, "no chão sólido não desce (y %.2f → %.2f)" % [y0, s.pos.y])
	return true


func _sem_tunel() -> bool:
	var e: Vector2 = Dados.palco().entradas["p1"]
	var sup := 263.35  # prateleira da estante logo acima da entrada p1 (x 395–451)
	var mesa := _chao(e.x, 400.0)
	# queda rápida sem segurar baixo: para na prateleira
	var a = _novo("ganondorf", e - Vector2(0, 300))
	a.passo(_e())
	a.passo(_e({"y": 1, "y_toque": true}))
	var pior := -INF
	for i in 38:
		a.passo(_e())
		pior = maxf(pior, a.pos.y)
	expect(pior <= sup + 0.5, "queda rápida não atravessa a prateleira (y máx %.2f, topo %.2f)" % [pior, sup])
	expect(a.no_chao, "pousou na prateleira")
	# segurando baixo atravessa as prateleiras e para na mesa; 40 passos de uma vez
	var b = _novo("ganondorf", e - Vector2(0, 300))
	b.passo(_e())
	b.passo(_e({"y": 1, "y_toque": true}))
	pior = -INF
	for i in 40:
		b.passo(_e({"y": 1}))
		pior = maxf(pior, b.pos.y)
	expect(pior <= mesa + 0.5, "segurando baixo não atravessa a mesa (y máx %.2f, mesa %.2f)" % [pior, mesa])
	expect(b.no_chao and b.pos.y > sup + 50.0, "chegou na mesa (y %.2f)" % b.pos.y)
	return true


func _borda() -> bool:
	var borda: Dictionary = Dados.palco().bordas[0]
	var bp: Vector2 = borda.pos
	# o atraso da borda (m_ledgeDelay, 15 quadros) corre primeiro no chão
	var l = _novo("meta_knight", Vector2(X_LIVRE, _chao(X_LIVRE, 400.0)))
	for i in 16:
		l.passo(_e())
	# caindo junto da borda esquerda da mesa, de frente para ela
	l.posicionar(bp + Vector2(-14.0, -60.0))
	l.face = 1
	var pegou := -1
	for i in 20:
		l.passo(_e())
		if l.estado == "pendurado":
			pegou = i
			break
	expect(pegou >= 0, "pegou a borda em até 20 passos")
	expect(l.pos.distance_to(bp) < 0.01, "pendurado no ponto da borda (%s)" % str(l.pos))
	for i in 6:
		l.passo(_e())
	l.passo(_e({"pulo": true, "pulo_p": true}))
	l.passo(_e({"pulo": true}))
	expect(l.estado == "ar", "pulo a partir da borda (estado %s)" % l.estado)
	return true


func _rodar(entradas: Array) -> Array:
	var l = _novo("meta_knight", Dados.palco().entradas["p1"])
	var out := []
	for e in entradas:
		l.passo(e)
		out.append([l.pos, l.vel])
	return out


func _determinismo() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2910
	var entradas := []
	for i in 300:
		var x := rng.randi_range(-1, 1)
		var y := rng.randi_range(-1, 1)
		var p := rng.randf() < 0.15
		entradas.append(_e({"x": x, "y": y, "x_toque": rng.randf() < 0.2, "y_toque": rng.randf() < 0.1,
			"pulo": p, "pulo_p": p}))
	var a := _rodar(entradas)
	var b := _rodar(entradas)
	var iguais := true
	for i in a.size():
		if a[i][0] != b[i][0] or a[i][1] != b[i][1]:
			iguais = false
			break
	expect(iguais, "as mesmas 300 entradas dão as mesmas posições e velocidades")
	return true


func _recuo_decai_depois_do_pulo() -> bool:
	# Character.initMidairJump zera o recuo vertical e chama resetKnockbackDecay: o horizontal continua a decair
	var l = _novo("ganondorf", Vector2(X_LIVRE, 200.0))
	for i in 4:
		l.passo(_e())
	l.vel_kb = Vector2(-6.0, -3.0)
	l.kb_decaimento = Vector2(0.15, 0.08)
	l._jump_count = 0
	l.passo(_e({"pulo": true, "pulo_p": true}))
	var depois: float = absf(l.vel_kb.x)
	for i in 20:
		l.passo(_e())
	expect(absf(l.vel_kb.x) < depois - 1.0, "o recuo horizontal continua decaindo depois do pulo no ar (%.2f → %.2f)" % [depois, absf(l.vel_kb.x)])
	return true


func _brilho_da_invencibilidade() -> bool:
	# Character.m_checkInvincible: invencível ou intangível, setBrightness com um brilho que começa em 25, sobe 3 por
	# quadro até passar de 50, desce até 15 e volta; sem os dois, brilho 0 (turnOffInvincibility)
	var l = _novo("meta_knight", Vector2(X_LIVRE, _chao(X_LIVRE, 400.0)))
	l.passo(_e())
	expect(l.brilho == 0.0, "sem invencibilidade, sem brilho (%.1f)" % l.brilho)
	l.invencivel = 40
	var visto := []
	for i in 45:
		l.passo(_e())
		visto.append(l.brilho)
	expect(visto.slice(0, 11) == [25.0, 28.0, 31.0, 34.0, 37.0, 40.0, 43.0, 46.0, 49.0, 52.0, 49.0],
		"sobe de 3 em 3 a partir de 25 e desce depois de 50 (%s)" % str(visto.slice(0, 11)))
	expect(visto.slice(0, 39).min() == 13.0, "desce até passar de 15 (mínimo %.1f)" % visto.slice(0, 39).min())
	expect(visto[-1] == 0.0, "acabou a invencibilidade: brilho 0 (%.1f)" % visto[-1])
	# setIntangibility(true) dos scripts de quadro (intangivel = -1, sem prazo) também brilha
	l.intangivel = -1
	l.passo(_e())
	expect(l.brilho > 0.0, "intangível sem prazo brilha (%.1f)" % l.brilho)
	return true
