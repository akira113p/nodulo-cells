extends SceneTree
## O pacote da empresa (data/pacotes/*.json): os dois pacotes validam, a validação pega erro, o override de Portugal troca o treinamento
## de LGPD pelo de RGPD de verdade (Regulatoria.carregar e o nó do treinamento), a troca persiste e "Publicar atualização" devolve só o item alterado.

const Pacote := preload("res://scripts/jornada/pacote.gd")
const Jornada := preload("res://scripts/jornada/jornada.gd")
const Kpis := preload("res://scripts/regulatorias/kpis.gd")
const Regulatoria := preload("res://scripts/regulatorias/regulatoria.gd")

var failures := 0
const TMP := "user://teste_jornada_pacote.cfg"


func _initialize() -> void:
	call_deferred("_run")


func expect(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		push_error("FALHOU: " + msg)


func _run() -> void:
	_validacao()
	_override()
	await _no_treinamento()
	_persistencia()
	_atualizacao()
	Pacote.redefinir()
	if failures == 0:
		print("PACOTE ok")
		quit(0)
	else:
		push_error("PACOTE failed: %d assertion(s)" % failures)
		quit(1)


func _validacao() -> void:
	for id in Pacote.IDS:
		var e := Pacote.validar(Pacote.carregar(id))
		expect(e.is_empty(), "%s valida sem erros: %s" % [id, str(e)])
		expect(Pacote.promessas(id).size() == 5, "%s tem as 5 promessas da vaga" % id)
		expect(Pacote.gatilhos(id).size() >= 4, "%s tem gatilhos" % id)
		expect(not Pacote.mudanca_pendente(id).is_empty(), "%s tem uma atualização v1.1 para publicar" % id)
	expect(Pacote.lei("nodulo_br") == "LGPD" and Pacote.lei("nodulo_pt") == "RGPD", "Brasil usa LGPD e Portugal usa RGPD")
	var ruim: Dictionary = (Pacote.carregar("nodulo_br") as Dictionary).duplicate(true)
	ruim["vaga"]["promessas"][0]["dono"] = "chefe"
	ruim["vaga"]["promessas"][1]["chamado"] = "c9_inexistente"
	ruim["gatilhos"][0]["promessa"] = "p_nada"
	ruim["mudancas"][0]["itens"] = ["reg_nao_existe"]
	ruim["regulacao"]["lei_dados"] = "XYZ"
	var e2 := Pacote.validar(ruim)
	expect(e2.size() >= 5, "a validação pega dono, chamado, gatilho, item e lei errados (%d erros)" % e2.size())
	expect(not Pacote.validar({}).is_empty() and not Pacote.validar({"empresa": {}}).is_empty(), "pacote vazio ou incompleto não valida")
	expect(not Pacote.escolher("nodulo_xx") and Pacote.ativo_id == "nodulo_br", "pacote desconhecido não é escolhido")


func _override() -> void:
	Pacote.redefinir()
	var br: Dictionary = Regulatoria.carregar()["treinamentos"]["reg_lgpd"]
	expect(String(br["titulo"]).begins_with("LGPD") and (br["cartas"] as Array).size() == 4, "Brasil: o treinamento original de LGPD")
	expect(Pacote.escolher("nodulo_pt"), "escolhe Portugal")
	var pt: Dictionary = Regulatoria.carregar()["treinamentos"]["reg_lgpd"]
	expect(String(pt["titulo"]).begins_with("RGPD"), "Portugal: o título vira RGPD")
	expect((pt["cartas"] as Array).size() == 5, "Portugal: cartas próprias do RGPD")
	var todo := JSON.stringify(pt["cartas"])
	expect(todo.contains("CNPD") and todo.contains("72 horas") and todo.contains("encarregado de proteção de dados"), "as cartas citam CNPD, 72 horas e o encarregado de proteção de dados")
	expect(not todo.contains("LGPD") and not todo.contains("ANPD"), "as cartas de Portugal não citam a lei do Brasil")
	expect(String(pt["npc"]) == "Doutora Peste" and int(pt["dia"]) == 5, "o NPC e o dia do treinamento continuam os mesmos")
	var outros: Dictionary = Regulatoria.carregar()["treinamentos"]
	expect(String(outros["reg_cyber"]["titulo"]).begins_with("Ciber") and outros.size() == 5, "os outros quatro treinamentos não mudam")
	Pacote.escolher("nodulo_br")
	expect(String(Regulatoria.carregar()["treinamentos"]["reg_lgpd"]["titulo"]).begins_with("LGPD"), "voltar ao Brasil volta o LGPD")


func _no_treinamento() -> void:
	Pacote.escolher("nodulo_pt")
	var r := Regulatoria.new()
	root.add_child(r)
	await process_frame
	expect(r.abrir("reg_lgpd") and String(r.cfg["titulo"]).begins_with("RGPD") and r.cartas.size() == 5, "o nó do treinamento abre o RGPD quando o pacote é o de Portugal")
	r.queue_free()
	Pacote.escolher("nodulo_br")


func _persistencia() -> void:
	DirAccess.remove_absolute(TMP)
	Pacote.redefinir()
	var j := Jornada.new()
	j.caminho = TMP
	j.grava = true
	j.kpis = Kpis.new()
	expect(j.trocar_pacote("nodulo_pt") and Pacote.ativo_id == "nodulo_pt", "trocar para Portugal")
	expect(not j.trocar_pacote("nodulo_pt"), "trocar para o mesmo pacote não faz nada")
	Pacote.publicar()
	j.salvar()
	Pacote.redefinir()
	expect(Pacote.ativo_id == "nodulo_br", "sem carregar, o padrão é o Brasil")
	var j2 := Jornada.new()
	j2.caminho = TMP
	j2.carregar()
	expect(Pacote.ativo_id == "nodulo_pt" and Pacote.versao_publicada() == "1.1", "a escolha e a versão publicada voltam do user://jornada.cfg")
	var sem := Jornada.new()
	sem.caminho = "user://teste_jornada_pacote_sem.cfg"
	sem.kpis = Kpis.new()
	sem.trocar_pacote("nodulo_br")
	expect(not FileAccess.file_exists("user://teste_jornada_pacote_sem.cfg"), "sem `grava` nada vai para o disco")
	DirAccess.remove_absolute(TMP)
	Pacote.redefinir()


func _atualizacao() -> void:
	Pacote.redefinir()
	var k := Kpis.new()
	k.grava = false
	for id in ["reg_lgpd", "reg_cyber", "reg_fraude"]:
		k.registrar_treino({"id": id, "acertos": 4, "total": 4, "medalha": "ouro", "nts": 5, "dia": 1})
	var j := Jornada.new()
	j.kpis = k
	j.iniciar()
	expect(String(j.mensagens[0]["texto"]).contains("Nossa cultura:") and String(j.mensagens[0]["texto"]).contains("Seu buddy:"), "as boas-vindas trazem a cultura do pacote")
	var antes := j.mensagens.size()
	expect(Pacote.versao_publicada() == "1.0" and not Pacote.mudanca_pendente().is_empty(), "começa na v1.0 com a v1.1 pendente")
	var r := j.publicar_atualizacao()
	expect(String(r["versao"]) == "1.1" and r["reabertos"] == ["reg_lgpd"], "publicar v1.1 reabre só o reg_lgpd")
	expect(not k.treinos.has("reg_lgpd") and k.treinos.has("reg_cyber") and k.treinos.has("reg_fraude"), "os outros treinamentos continuam concluídos")
	expect(j.revisar.has("reg_lgpd") and j.revisar.size() == 1, "o item alterado fica marcado para revisar")
	expect(j.mensagens.size() == antes + 1 and String(j.mensagens[-1]["origem"]) == "mudanca" and not bool(j.mensagens[-1]["lida"]), "chega a mensagem da atualização ao celular, não lida")
	expect(Pacote.versao_publicada() == "1.1" and Pacote.mudanca_pendente().is_empty() and j.publicar_atualizacao().is_empty(), "publicar de novo não faz nada")
	k.registrar_treino({"id": "reg_lgpd", "acertos": 3, "total": 4, "medalha": "prata", "nts": 4, "dia": 5})
	j.treino_concluido("reg_lgpd")
	expect(j.revisar.is_empty(), "refazer o treinamento tira a marca de revisar")
	# trocar de pacote devolve o treinamento de dados, que mudou de lei
	var j2 := Jornada.new()
	j2.kpis = k
	expect(j2.trocar_pacote("nodulo_pt") and not k.treinos.has("reg_lgpd") and k.treinos.has("reg_cyber"), "Brasil para Portugal devolve só o treinamento de dados")
	Pacote.redefinir()
