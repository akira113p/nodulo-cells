extends SceneTree
## A Mesa do RH: coorte simulada de 24 com o rótulo DEMONSTRAÇÃO, risco como regra aberta com motivos coerentes, agregação por promessa,
## o `risco()` antigo intacto, e a tela desenhando as quatro abas, o aviso de dado sensível, os gatilhos e o pacote.

const MAIN_SCENE := preload("res://scenes/main.tscn")
const Pacote := preload("res://scripts/jornada/pacote.gd")
const Jornada := preload("res://scripts/jornada/jornada.gd")
const Mesa := preload("res://scripts/jornada/mesa_rh.gd")
const Kpis := preload("res://scripts/regulatorias/kpis.gd")

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func expect(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		push_error("FALHOU: " + msg)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	Pacote.redefinir()
	_coorte()
	_risco()
	_agregacao()
	_risco_antigo()
	await _tela()
	await _no_jogo()
	Pacote.redefinir()
	if failures == 0:
		print("MESA_RH ok")
		quit(0)
	else:
		push_error("MESA_RH failed: %d assertion(s)" % failures)
		quit(1)


func _coorte() -> void:
	var d: Dictionary = Mesa.carregar_coorte()
	var c: Array = d["coorte"]
	expect(c.size() == 24, "a coorte tem 24 estagiários")
	expect(String(d["rotulo"]) == "DEMONSTRAÇÃO" and Mesa.ROTULO == "DEMONSTRAÇÃO", "a coorte leva o rótulo DEMONSTRAÇÃO")
	var ids := {}
	for e in c:
		expect(String(e["rotulo"]) == "DEMONSTRAÇÃO", "o estagiário %s leva o rótulo" % e["id"])
		ids[String(e["id"])] = true
		for k in ["id", "area", "dia", "promessas", "conclusao", "nts", "pulso_min"]:
			expect(e.has(k), "campo %s no estagiário %s" % [k, e["id"]])
		for p in Pacote.promessas():
			expect(String(e["promessas"].get(String(p["id"]), "")) in Kpis.CHECAGENS, "estagiário %s: resposta válida em %s" % [e["id"], p["id"]])
		expect(int(e["dia"]) >= 1 and int(e["dia"]) <= 90 and float(e["conclusao"]) <= 1.0, "dia e conclusão dentro dos limites")
	expect(ids.size() == 24, "ids únicos")
	expect(JSON.stringify(Mesa.carregar_coorte()) == JSON.stringify(d), "a coorte é determinística: carregar duas vezes dá o mesmo")
	expect(Mesa.areas(c).size() == 4, "quatro áreas na coorte")
	var src := FileAccess.get_file_as_string("res://scripts/jornada/mesa_rh.gd")
	expect(src.contains('"MESA DO RH · %s" % ROTULO') and src.contains("SIMULADA, não é gente real"), "o cabeçalho fixo e o aviso de simulação estão na tela")
	expect(src.contains("VOCÊ (REAL)") and src.contains("só esta linha vem do jogo") or src.contains("Só esta linha vem do jogo"), "a linha Você (real) é separada e explicada")


func _risco() -> void:
	var av := Mesa.avaliar(Mesa.carregar_coorte()["coorte"])
	var cnt := Mesa.contagem_risco(av)
	expect(av.size() == 24 and cnt[0] + cnt[1] + cnt[2] == 24 and cnt[0] > 0 and cnt[1] > 0 and cnt[2] > 0, "os três níveis de risco aparecem na coorte (%s)" % str(cnt))
	for a in av:
		var n := int(a["nivel"])
		var p := int(a["pontos"])
		expect((n == 2) == (p >= Kpis.RISCO_ALTO) and (n >= 1) == (p >= Kpis.RISCO_MEDIO), "nível %d coerente com %d pontos" % [n, p])
		expect(not (a["motivos"] as Array).is_empty(), "todo estagiário tem motivo por extenso")
		if p == 0:
			expect(String(a["motivos"][0]).begins_with("Nenhum sinal"), "sem pontos, o motivo diz que não há sinal")
		else:
			expect(not String(a["motivos"][0]).begins_with("Nenhum sinal"), "com pontos, o motivo aponta o sinal")
	for i in av.size() - 1:
		expect(int(av[i]["pontos"]) >= int(av[i + 1]["pontos"]), "a lista vem do mais arriscado para o menos")
	var base := {"donos": Pacote.donos(), "textos": Pacote.textos(), "pulso_min": 0, "nts": 0.0, "ofensiva_quebrou": false, "dia": 5, "conclusao": 1.0}
	var gestor: Dictionary = base.duplicate()
	gestor["promessas"] = {"p_1on1": "nao_acontece"}
	var equipe: Dictionary = base.duplicate()
	equipe["promessas"] = {"p_prazo": "nao_acontece"}
	var rg := Kpis.motivos_risco(gestor)
	var re := Kpis.motivos_risco(equipe)
	expect(int(rg["pontos"]) == 2 * int(re["pontos"]) and int(re["pontos"]) == 1, "promessa do gestor que não acontece pesa o dobro")
	expect(String(rg["motivos"][0]).contains("1:1 semanal com o gestor") and String(rg["motivos"][0]).contains("peso dobrado"), "o motivo cita a promessa e o peso dobrado")
	var tudo: Dictionary = base.duplicate()
	tudo["promessas"] = {"p_1on1": "nao_acontece", "p_feedback": "ninguem_falou", "p_plano": "nao_acontece"}
	tudo["pulso_min"] = 2
	tudo["nts"] = 2.5
	tudo["ofensiva_quebrou"] = true
	tudo["dia"] = 30
	tudo["conclusao"] = 0.2
	var rt := Kpis.motivos_risco(tudo)
	expect(int(rt["pontos"]) == 2 + 2 + 1 + 2 + 1 + 1 + 1 and int(rt["nivel"]) == 2 and (rt["motivos"] as Array).size() == 7, "a soma dos pontos e os 7 motivos batem (%d)" % int(rt["pontos"]))
	expect(int(Kpis.motivos_risco(base.merged({"promessas": {"p_1on1": "acontece"}}))["nivel"]) == 0, "promessa que acontece não pesa")


func _agregacao() -> void:
	var c: Array = Mesa.carregar_coorte()["coorte"]
	var ag := Mesa.agregar(c)
	for p in Pacote.promessas():
		var pid := String(p["id"])
		var certo := 0
		for e in c:
			if e["promessas"][pid] == "acontece":
				certo += 1
		var d: Dictionary = ag[pid]
		expect(int(d["total"]) == 24 and int(d["acontece"]) == certo and absf(float(d["pct"]) - float(certo) / 24.0) < 0.0001, "agregação de %s: %d de 24" % [pid, certo])
		expect(int(d["acontece"]) + int(d["nao_acontece"]) + int(d["ninguem_falou"]) == 24, "as três respostas somam 24 em " + pid)
	var soma := 0
	for a in Mesa.areas(c):
		soma += int(Mesa.agregar(c, String(a))["p_1on1"]["total"])
	expect(soma == 24 and int(Mesa.agregar(c, "Atendimento")["p_1on1"]["total"]) == 8, "o filtro por área reparte os 24 (Atendimento tem 8)")
	var freq := Mesa.motivos_frequentes(Mesa.avaliar(c))
	expect(freq.size() == 5 and int(freq[0][1]) >= int(freq[4][1]), "os motivos mais frequentes vêm em ordem")
	var g: Dictionary = Pacote.gatilhos()[0]
	var n := 0
	for e in c:
		if e["promessas"][String(g["promessa"])] == String(g["quando"]):
			n += 1
	expect(Mesa.quantos_acionam(c, g) == n and n > 0, "a coorte simulada aciona o gatilho do 1:1 em %d estagiários" % n)


## O `risco()` de antes da Mesa continua com o mesmo comportamento.
func _risco_antigo() -> void:
	var cfg := {"missoes_onboarding": [{"id": "reg_a", "fase": "regulamentar", "dia": 20}, {"id": "reg_b", "fase": "regulamentar", "dia": 22}]}
	var k := Kpis.new()
	expect(k.risco(cfg, {}) == 0, "sem nada, risco baixo")
	k.pulsos = {"1": 2}
	expect(k.risco(cfg, {}) == 2, "pesquisa com nota 2 vale alto")
	k.pulsos = {"1": 3, "5": 3}
	expect(k.risco(cfg, {}) == 1, "pulso médio abaixo de 3,5 vale médio")
	k.treinos = {"reg_a": {"acertos": 1, "total": 4, "medalha": "bronze", "nts": 2, "dia": 20}}
	expect(k.risco(cfg, {"reg_a": true}) == 2, "pulso médio, utilidade baixa e conclusão baixa: alto")
	k = Kpis.new()
	k.ofensiva_quebrou = true
	expect(k.risco(cfg, {}) == 1, "ofensiva quebrada vale médio")
	expect(Kpis.nome_risco(0) == "baixo" and Kpis.nome_risco(1) == "médio" and Kpis.nome_risco(2) == "alto", "os nomes do risco")


func _tela() -> void:
	var j := Jornada.new()
	j.kpis = Kpis.new()
	j.kpis.grava = false
	j.iniciar()
	var m := Mesa.new()
	m.jornada = j
	root.add_child(m)
	await process_frame
	expect(not m.aberta and not m.visible, "a Mesa nasce fechada")
	expect(m.abrir() and m.aberta and m.avaliacao.size() == 24 and not m.abrir(), "abre com a coorte de 24 e não abre duas vezes")
	for a in 4:
		m.ir_para_aba(a)
		for i in 2:
			await process_frame
	expect(m.quadros >= 8, "as quatro abas desenham sem erro (%d quadros)" % m.quadros)
	m.ir_para_aba(0)
	var ev := InputEventKey.new()
	ev.pressed = true
	ev.keycode = KEY_TAB
	m._input(ev)
	expect(m.area_sel == "Atendimento", "Tab muda a área do placar")
	m.ir_para_aba(1)
	expect(m.modo == "agregado", "a coorte começa na visão agregada, sem nomes")
	m.acionar("ver_lista")
	expect(m.modo == "aviso", "a lista individual fica atrás do aviso de dado sensível")
	await process_frame
	m.acionar("continuar")
	expect(m.modo == "lista" and m.sel == 0, "depois do aviso, a lista individual")
	ev = InputEventKey.new()
	ev.pressed = true
	ev.keycode = KEY_DOWN
	m._input(ev)
	await process_frame
	expect(m.sel == 1, "seta para baixo escolhe o próximo estagiário")
	ev = InputEventKey.new()
	ev.pressed = true
	ev.keycode = KEY_ESCAPE
	m._input(ev)
	expect(m.aberta and m.modo == "agregado", "Esc sai da lista e volta ao agregado sem fechar a Mesa")
	# gatilhos: enviar empurra a mensagem
	m.ir_para_aba(2)
	var n := j.mensagens.size()
	expect(m.enviar(0) and j.mensagens.size() == n + 1 and not m.enviar(0), "'Enviar' empurra a mensagem para o celular uma vez")
	# pacote: trocar e publicar
	m.ir_para_aba(3)
	expect(m.trocar_pacote("nodulo_pt") and Pacote.lei() == "RGPD", "a Mesa troca para Portugal")
	expect(String(m.titulo_dados()["titulo"]).begins_with("RGPD"), "e o treinamento de dados vira RGPD")
	expect(not m.publicar().is_empty() and m.publicar().is_empty(), "'Publicar atualização' publica uma vez")
	await process_frame
	m.fechar()
	expect(not m.aberta and not m.visible, "a Mesa fecha")
	m.queue_free()
	Pacote.redefinir()


func _no_jogo() -> void:
	var game: Node = MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	var sis = game.sistema
	sis.autosave_ativo = false
	sis.kpis.grava = false
	sis.kpis.checagens = {}
	sis.kpis.registrar_checagem("c1_lideranca", "nao_acontece")
	expect(sis.mesa.abrir() and sis.regulatorias.ativa and game.is_player_control_frozen(), "com a Mesa aberta o estagiário fica parado")
	for i in 3:
		await process_frame
	expect(sis.mesa.quadros >= 1, "a Mesa desenha dentro do jogo, com a linha Você (real)")
	var si: Dictionary = sis.jornada.sinais_reais(game.config, game.completed_missions)
	expect(si["promessas"] == {"p_1on1": "nao_acontece"} and int(Kpis.motivos_risco(si)["nivel"]) == 1, "Você (real): 1:1 não acontece vira risco médio")
	sis.mesa.trocar_pacote("nodulo_pt")
	expect(String(sis.dados_treinos["reg_lgpd"]["titulo"]).begins_with("RGPD"), "o sistema passa a mostrar o treinamento de RGPD")
	sis.mesa.fechar()
	expect(not sis.regulatorias.ativa, "fechar a Mesa solta o estagiário")
	game.queue_free()
	await process_frame
