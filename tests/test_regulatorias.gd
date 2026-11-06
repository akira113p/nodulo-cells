extends SceneTree
## Os cinco treinamentos regulatórios e a jornada de 90 dias: dados válidos, fila que só termina com tudo certo, medalha, NTS, ofensiva,
## pontos de contato, risco de evasão e o diálogo dos NPCs abrindo o treinamento de verdade no jogo.

const MAIN_SCENE := preload("res://scenes/main.tscn")
const Kpis := preload("res://scripts/regulatorias/kpis.gd")
const Regulatoria := preload("res://scripts/regulatorias/regulatoria.gd")
const Salvar := preload("res://scripts/sistema/salvar.gd")

var failures := 0


func _initialize() -> void:
	_dados()
	_fila()
	_tempo()
	_kpis()
	await _no_jogo()
	if failures == 0:
		print("REGULATORIAS ok")
		quit(0)
	else:
		push_error("REGULATORIAS failed: %d assertion(s)" % failures)
		quit(1)


func _dados() -> void:
	var d := Regulatoria.carregar()
	var t: Dictionary = d["treinamentos"]
	expect(t.size() == 5, "cinco treinamentos: LGPD, ciber, assédio, compliance e fraude")
	var cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/onboarding_config.json"))
	var ids := {}
	for m in cfg["missoes_onboarding"]:
		ids[m["id"]] = m
	var npcs := {}
	for sala in cfg["salas"]:
		for n in sala.get("npcs", []):
			if n.has("treinamento"):
				npcs[n["treinamento"]] = [n["nome"], sala["missoes"]]
	for id in t:
		var tr: Dictionary = t[id]
		expect(ids.has(id) and ids[id]["fase"] == "regulamentar", "%s é missão regulamentar" % id)
		expect(npcs.has(id) and npcs[id][0] == tr["npc"], "%s: o NPC %s abre o treinamento" % [id, tr["npc"]])
		expect(npcs.has(id) and (npcs[id][1] as Array).has(id), "%s aparece nas missões da sala do NPC" % id)
		for c in tr["cartas"]:
			var n: int = (c["opcoes"] as Array).size() if c.has("opcoes") else (tr["opcoes_fixas"] as Array).size()
			expect(n >= 2 and int(c["certa"]) >= 0 and int(c["certa"]) < n, "%s: carta com resposta certa dentro das opções" % id)
			expect(String(c["explica"]).length() > 20, "%s: toda carta explica o porquê" % id)
	for dia in Kpis.CONTATOS:
		expect(d["pulsos"].has(str(dia)), "pesquisa de pulso do dia %d" % dia)


func _fila() -> void:
	var r := Regulatoria.new()
	root.add_child(r)
	expect(r.abrir("reg_lgpd") and r.ativa and r.estado == "carta", "o treinamento abre na primeira carta")
	var total := r.cartas.size()
	var errada := 1 if int(r.carta_atual()["certa"]) == 0 else 0
	r.responder(errada)
	expect(r.estado == "feedback" and not r.ultimo_certo and r.fila.size() == total, "errou: explica e a carta continua na fila")
	r.continuar()
	expect(r.fila.size() == total and int(r.fila[total - 1]) == 0, "a carta errada volta para o fim da fila")
	var guard := 0
	while r.estado == "carta" and guard < 40:
		r.responder(int(r.carta_atual()["certa"]))
		r.continuar()
		guard += 1
	expect(r.estado == "nts" and r.fila.is_empty(), "só vai para a nota depois de todas as cartas certas")
	r.nota(4)
	expect(r.estado == "fim" and r.res["acertos"] == total - 1 and r.res["medalha"] == "prata" and r.res["nts"] == 4, "um erro: medalha de prata e NTS 4 (%s)" % [r.res])
	var visto := [{}]
	r.concluida.connect(func(x): visto[0] = x)
	r.encerrar()
	expect(not r.ativa and visto[0].get("id", "") == "reg_lgpd", "encerrar devolve o resultado e libera o jogo")
	r.abrir("reg_fraude")
	for i in r.cartas.size():
		r.responder(int(r.carta_atual()["certa"]))
		r.continuar()
	r.nota(5)
	expect(r.res["medalha"] == "ouro", "tudo certo de primeira: ouro")
	r.encerrar()
	r.free()


func _tempo() -> void:
	var r := Regulatoria.new()
	root.add_child(r)
	r.abrir("reg_cyber")
	expect(r.restante == 20.0, "cada e-mail do ciber tem 20 s")
	r._process(21.0)
	expect(r.estado == "feedback" and not r.ultimo_certo and r.fila.size() == r.cartas.size(), "o tempo acabou: conta como erro e a carta volta")
	r.free()


func _kpis() -> void:
	var cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/onboarding_config.json"))
	var k := Kpis.new()
	var hoje := ["2026-11-06"]
	k.hoje_fn = func() -> String: return hoje[0]
	k.registrar_sessao()
	expect(k.streak == 1, "primeiro dia: ofensiva 1")
	k.registrar_sessao()
	expect(k.streak == 1, "mesmo dia: a ofensiva não soma duas vezes")
	hoje[0] = "2026-11-07"
	k.registrar_sessao()
	expect(k.streak == 2 and not k.ofensiva_quebrou, "dia seguinte: ofensiva 2")
	hoje[0] = "2026-11-10"
	k.registrar_sessao()
	expect(k.streak == 1 and k.ofensiva_quebrou, "pulou dias: a ofensiva zera e fica marcada como quebrada")
	expect(k.risco(cfg, {}) == 1, "ofensiva quebrada sozinha: risco médio")
	var feitas := {"cracha_recepcao": true}
	expect(k.dia_virtual(cfg, feitas) == 1 and k.contato_pendente(1) == 1, "crachá é o dia 1 e abre o ponto de contato 1")
	k.registrar_pulso(1, 4)
	expect(k.contato_pendente(1) == 0 and k.contato_pendente(7) == 5, "respondido o dia 1, o próximo pendente é o dia 5")
	k.registrar_pulso(5, 2)
	expect(k.risco(cfg, feitas) == 2, "pesquisa com nota 2 (não sabe com quem falar): risco alto")
	k.registrar_treino({"id": "reg_cyber", "acertos": 5, "total": 5, "medalha": "ouro", "nts": 5, "dia": 1})
	expect(is_equal_approx(k.conclusao(k.total_regulatorias(cfg)), 0.2) and k.nts_medio() == 5.0, "um de cinco treinamentos: 20% e NTS 5")
	feitas["dossies_cultura"] = true
	expect(k.rampagem(cfg, feitas) > 0.2 and k.rampagem(cfg, feitas) < 0.4, "duas de oito missões específicas: rampagem de 25%")
	var arq := Kpis.new()
	arq.caminho = "user://kpis_teste.cfg"
	arq.grava = true
	arq.registrar_treino({"id": "reg_lgpd", "acertos": 4, "total": 4, "medalha": "ouro", "nts": 5, "dia": 5})
	arq.registrar_pulso(1, 3)
	var lido := Kpis.new()
	lido.caminho = "user://kpis_teste.cfg"
	lido.carregar()
	expect(lido.treinos.has("reg_lgpd") and int(lido.pulsos["1"]) == 3, "os indicadores voltam do arquivo")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://kpis_teste.cfg"))


func _no_jogo() -> void:
	Salvar.caminho_atual = "user://save_inexistente_reg.cfg"
	var game := MAIN_SCENE.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	var sis = game.sistema
	expect(sis.kpis != null and sis.regulatorias != null and sis.kpi_hud != null, "o sistema monta KPIs, treinamento e painel")
	game.load_room(0, 285.0)
	await process_frame
	game.load_room(1, 200.0)
	await process_frame
	var npc := {"nome": "Doutora Peste", "treinamento": "reg_lgpd", "dialogos": ["a", "b"]}
	game.dialogue_npc = npc
	game.dialogue_lines = npc["dialogos"]
	game.dialogue_idx = 1
	game.dialogue_active = true
	game._advance_dialogue()
	expect(sis.regulatorias.ativa and sis.regulatorias.id == "reg_lgpd", "o fim do diálogo abre o treinamento do NPC")
	expect(game.is_player_control_frozen(), "o jogo fica parado durante o treinamento")
	var r = sis.regulatorias
	var guard := 0
	while r.estado == "carta" and guard < 20:
		r.responder(int(r.carta_atual()["certa"]))
		r.continuar()
		guard += 1
	r.nota(5)
	r.encerrar()
	expect(bool(game.completed_missions.get("reg_lgpd", false)) and sis.kpis.treinos.has("reg_lgpd"), "concluir registra a missão e o KPI")
	expect(not sis.abrir_treinamento("reg_lgpd"), "treinamento já feito não reabre")
	game.queue_free()
	await process_frame


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
