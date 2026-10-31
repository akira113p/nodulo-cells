extends SceneTree

# Especiais do Meta Knight, do Ganondorf e do estagiário: scripts de quadro do SWF (literais) e as rotinas
# calculadas portadas em scripts/ssf2/ssf2_golpes.gd (fonte em docs/ssf2/especiais.md).

const Dados := preload("res://scripts/ssf2/ssf2_dados.gd")
const Motor := preload("res://scripts/ssf2/ssf2_motor.gd")
const Partida := preload("res://scripts/ssf2/ssf2_partida.gd")

const X0 := 470.0

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for secao in ["_shuttle_loop", "_warlock_armadura", "_flame_choke", "_drill_rush_varios_acertos", "_caneca",
			"_soco_subindo", "_jab_apertando_rapido", "_rajada_e_finalizador", "_rajada_termina_com_ko"]:
		if call(secao) != true:
			expect(false, "seção %s não terminou (erro de script?)" % secao)
	if falhas > 0:
		push_error("SSF2_GOLPES falhou: %d" % falhas)
		quit(1)
		return
	print("SSF2_GOLPES ok")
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


func _partida(adversario: String, dx: float):
	var p = Partida.new(Dados.palco(), ["estagiario", adversario], 2)
	p.fase = "luta"
	p.lutadores[0].posicionar(Vector2(X0, _chao(X0)))
	p.lutadores[0].face = 1
	p.lutadores[1].posicionar(Vector2(X0 + dx, _chao(X0 + dx)))
	p.lutadores[1].face = -1
	return p


func _shuttle_loop() -> bool:
	var p = _partida("meta_knight", 300.0)
	var m = p.lutadores[1]
	var y0: float = m.pos.y
	var subiu := 0.0
	var indefeso := false
	var tocou := false
	for i in 120:
		p.passo([_e(), _e({"y": -1, "y_toque": i == 0, "especial_p": i == 0})])
		subiu = maxf(subiu, y0 - m.pos.y)
		if m.estado == "indefeso":
			indefeso = true
		if indefeso and m.no_chao:
			tocou = true
			break
	expect(subiu >= 60.0, "Shuttle Loop sobe 60 px ou mais (subiu %.1f)" % subiu)
	expect(indefeso, "depois do Shuttle Loop fica indefeso")
	expect(tocou, "indefeso até tocar o chão")
	return true


func _warlock_armadura() -> bool:
	var p = _partida("ganondorf", 30.0)
	var e = p.lutadores[0]
	var g = p.lutadores[1]
	var ativo := []
	var manteve := true
	for i in 60:
		var q: int = g.quadro if g.golpe_atual == "b" else -1
		var jab := q >= 10 and q <= 30 and (q - 10) % 8 == 0
		p.passo([_e({"ataque_p": jab}), _e({"especial_p": i == 0})])
		if g.quadro >= 10 and g.quadro <= 31 and g.golpe_atual != "b" and i < 40:
			manteve = false
		for ev in p.eventos:
			if String(ev.t) == "acerto" and int(ev.atacante) == 1:
				ativo.append(g.quadro)
		if not ativo.is_empty():
			break
	expect(manteve, "a super armadura segura o Warlock Punch durante os jabs")
	expect(not ativo.is_empty() and int(ativo[0]) >= 32 and int(ativo[0]) <= 33, "o soco acerta nos quadros 32–33 (acertou em %s)" % str(ativo))
	return true


func _flame_choke() -> bool:
	var p = _partida("ganondorf", 40.0)
	var e = p.lutadores[0]
	var d: Dictionary = Dados.lutador("ganondorf").ataques.b_forward
	var maior := 0.0
	for nome in d.attackBoxes:
		maior = maxf(maior, float(d.attackBoxes[nome].damage))
	var agarrou := false
	for i in 90:
		p.passo([_e(), _e({"x": -1, "x_toque": i == 0, "especial_p": i == 0})])
		if e.estado == "agarrado":
			agarrou = true
	expect(agarrou, "o Flame Choke agarra o estagiário")
	expect(absf(e.dano - maior * 1.05) < 0.01, "dano do b_forward dos dados (%.2f; esperado %.2f)" % [e.dano, maior * 1.05])
	expect(e.no_chao, "o estagiário termina no chão (%s)" % e.estado)
	return true


func _drill_rush_varios_acertos() -> bool:
	var p = _partida("meta_knight", 25.0)
	for i in 80:
		p.passo([_e(), _e({"x": -1, "x_toque": i == 0, "especial_p": i == 0})])
	var n := int(p.acertos[0].get("b_forward", 0))
	expect(n >= 2, "o Drill Rush encostado acerta duas vezes ou mais (acertou %d)" % n)
	return true


func _caneca() -> bool:
	# os dois no tampo da mesa (até x 574; depois dele a gaveta é um degrau mais alto)
	var p = _partida("ganondorf", 80.0)
	var e = p.lutadores[0]
	var g = p.lutadores[1]
	var bola: Dictionary = Dados.lutador("estagiario").projeteis.caneca
	var esperado := float(bola.attack_idle.attackBoxes.attackBox.damage) * 1.05
	var maximo := 0
	for i in 60:
		p.passo([_e({"especial_p": i == 0}), _e()])
		maximo = maxi(maximo, p.projeteis.size())
		if g.dano > 0.0:
			break
	expect(maximo == 1, "o b do estagiário cria uma caneca (criou %d)" % maximo)
	expect(absf(g.dano - esperado) < 0.0001, "a caneca causa o dano da bola de fogo do Mario (%.4f; esperado %.4f)" % [g.dano, esperado])
	p.passo([_e(), _e()])
	expect(p.projeteis.is_empty(), "a caneca some ao acertar")
	return true


func _soco_subindo() -> bool:
	var p = _partida("ganondorf", 300.0)
	var e = p.lutadores[0]
	var y0: float = e.pos.y
	var subiu := 0.0
	var indefeso := false
	for i in 60:
		p.passo([_e({"y": -1, "y_toque": i == 0, "especial_p": i == 0}), _e()])
		subiu = maxf(subiu, y0 - e.pos.y)
		if e.estado == "indefeso":
			indefeso = true
	expect(subiu >= 50.0, "o soco subindo sobe 50 px ou mais (subiu %.1f)" % subiu)
	expect(indefeso, "termina indefeso")
	return true


func _jab_apertando_rapido() -> bool:
	# J apertado a cada 2 passos desde o primeiro: o aperto feito antes do quadro ativo fica guardado
	# um único aperto no passo seguinte ao começo de cada soco, antes do quadro ativo dele
	var p = _partida("ganondorf", 300.0)
	var e = p.lutadores[0]
	var seq := []
	var apertar := true
	for i in 60:
		p.passo([_e({"ataque_p": apertar, "ataque": apertar}), _e()])
		apertar = false
		if e.estado == "golpe" and (seq.is_empty() or seq[-1] != e.golpe_atual):
			seq.append(e.golpe_atual)
			apertar = seq.size() < 3
	expect(seq.slice(0, 3) == ["a", "a2", "a3"], "J,J,J rápido sai a, a2, a3 (saiu %s)" % [seq])
	return true


func _rajada_e_finalizador() -> bool:
	var p = _partida("ganondorf", 30.0)
	var e = p.lutadores[0]
	var g = p.lutadores[1]
	var acertos_rajada := 0
	var viu_finish := false
	var dano_finish := 0.0
	var antes: float = g.dano
	for i in 150:
		var apertando := i < 90
		p.passo([_e({"ataque_p": apertando, "ataque": apertando}), _e()])
		var d: float = g.dano - antes
		antes = g.dano
		if e.golpe_atual == "a_rajada" and d > 0.0:
			if e.rotulo_atual() == "finish":
				dano_finish = maxf(dano_finish, d)
			else:
				acertos_rajada += 1
		if e.golpe_atual == "a_rajada" and e.rotulo_atual() == "finish":
			viu_finish = true
	expect(acertos_rajada > 1, "a rajada acerta mais de uma vez (%d)" % acertos_rajada)
	expect(viu_finish, "soltar J leva a rajada ao finalizador")
	# jabFinishStats do Meta Knight: dano 3 (com o mesmo fator de dano dos outros golpes)
	expect(dano_finish >= 2.5 and dano_finish <= 3.5, "o finalizador tira o dano do jabFinishStats (%.2f)" % dano_finish)
	return true


func _rajada_termina_com_ko() -> bool:
	var p = _partida("ganondorf", 30.0)
	var e = p.lutadores[0]
	var na_rajada := -1
	for i in 200:
		var apertando := na_rajada < 0 or i < na_rajada + 10
		p.passo([_e({"ataque_p": apertando, "ataque": apertando}), _e()])
		if na_rajada < 0 and e.golpe_atual == "a_rajada":
			na_rajada = i
			p.forcar_ko(1)
		if na_rajada >= 0 and i > na_rajada + 70:
			break
	expect(na_rajada >= 0, "chegou à rajada")
	expect(e.estado != "golpe", "com o adversário nocauteado e J solto, a rajada termina (estado %s)" % e.estado)
	return true
