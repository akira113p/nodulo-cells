extends SceneTree

# A faxina visual do Subsolo (data/subsolo_limpo.json): no máximo 1 efeito ambiente por área, chuva e faíscas raras, referências que prendem ou
# ferem barradas onde há tarefas, alarme fraco e sem pulso fora da antecâmara e da fuga, glitch mais raro e só com os efeitos limpos.
# O glitch da realidade continua existindo (a identidade do jogo): o teste confere que ele só ficou mais espaçado.

const Limpo := preload("res://scripts/subsolo/subsolo_limpo.gd")
const Vfx := preload("res://scripts/subsolo/subsolo_vfx.gd")
const Polish := preload("res://scripts/subsolo/subsolo_polish.gd")
const Ref := preload("res://scripts/subsolo/subsolo_referencias.gd")
const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	expect(not Limpo.ativo, "sem janela a faxina fica desligada (os outros testes seguem os valores originais)")
	expect(Limpo.numero("vinheta", 1.0) == 1.0 and Limpo.ambiente("hub") == "" and Limpo.tipos_barrados("hub").is_empty(), "desligada, tudo devolve o padrão")
	Limpo.ativo = true
	await _ambiente()
	await _referencias()
	_dados()
	Limpo.ativo = false
	if falhas > 0:
		push_error("LIMPO falhou: %d" % falhas)
		quit(1)
		return
	print("LIMPO ok")
	quit(0)


func _ambiente() -> void:
	var vfx: Node2D = Vfx.new()
	var pol: Node2D = Polish.new()
	root.add_child(vfx)
	root.add_child(pol)
	await process_frame
	for id in Mapa.carregar()["ordem"]:
		var area: Dictionary = Mapa.area(id)
		vfx.configurar_ambiente(id, area)
		pol.configurar(id, area)
		var ligados := 0
		for tipo in vfx._ambiente_emissores:
			if not (vfx._ambiente_emissores[tipo] as Array).is_empty():
				ligados += 1
		var unico := Limpo.ambiente(id)
		expect(unico != "", "%s: tem um ambiente definido" % id)
		match unico:
			"vapor":
				expect(ligados <= 1 and not (vfx._ambiente_emissores["vapor"] as Array).is_empty(), "%s: só vapor no VFX (%d)" % [id, ligados])
				expect((pol._emissores["energia"] as Array).size() == 0 and (pol._emissores["glitch"] as Array).is_empty() and (pol._emissores["fumaca"] as Array).is_empty(), "%s: nada no polimento" % id)
			"arcos":
				expect(ligados == 0, "%s: o VFX fica quieto (%d)" % [id, ligados])
				var racks := 0
				for pr in area.get("props", []):
					if String(pr["o"]) == "server_rack":
						racks += 1
				expect((pol._emissores["energia"] as Array).size() == ceili(float(racks) / 4.0) and (pol._emissores["glitch"] as Array).is_empty() and (pol._emissores["fumaca"] as Array).is_empty(), "%s: arcos em 1 de 4 racks e mais nada" % id)
			"luz", "nenhum":
				expect(ligados == 0 and (pol._emissores["energia"] as Array).is_empty() and (pol._emissores["glitch"] as Array).is_empty() and (pol._emissores["fumaca"] as Array).is_empty(), "%s: sem efeito ambiente (%s)" % [id, unico])
			"fogo":
				expect(id == "fuga" and not (vfx._ambiente_emissores["fogo"] as Array).is_empty(), "%s: o fogo da fuga fica inteiro" % id)
	vfx.queue_free()
	pol.queue_free()


func _referencias() -> void:
	var n: Node2D = Ref.new()
	root.add_child(n)
	await process_frame
	for id in ["corredor_racks", "hub"]:
		n.area(id)
		var barrados: Array = Limpo.tipos_barrados(id)
		expect(not barrados.is_empty(), "%s: tem tipos barrados" % id)
		for it in n._itens:
			expect(not (String(it["r"]["tipo"]) in barrados), "%s: %s fica de fora" % [id, it["r"]["id"]])
		expect(n._itens.size() >= 2, "%s: sobram ao menos 2 referências (%d)" % [id, n._itens.size()])
	n.area("antecamara")
	expect(n._itens.size() == 5, "a antecâmara (a cena de entrada) fica como está (%d)" % n._itens.size())
	n.queue_free()


func _dados() -> void:
	var d := Limpo.dado()
	var chuva: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/subsolo_chuva.json"))
	for id in d["chuva"]["taxa"]:
		expect(float(d["chuva"]["taxa"][id]) <= 0.3 and float(d["chuva"]["taxa"][id]) < float(chuva["areas"][id]["taxa"]), "%s: a chuva ficou mais rara" % id)
	expect(not d["chuva"]["taxa"].has("fuga") and int(d["chuva"]["limite"]) <= 8, "a fuga mantém a chuva e o teto cai")
	expect(d["chuva"]["eventos_em"] == ["antecamara", "fuga"], "inverso e mundo só na antecâmara e na fuga")
	expect(float(d["faiscas"]["intervalo"][0]) >= 5.0 and float(d["faiscas"]["falha_maquina"]) == 0.0, "faíscas de rack a cada 5 s ou mais")
	expect(float(d["alarme"]["alfa"]) <= 0.1 and float(d["alarme"]["tremor"]) == 0.0, "alarme fraco, fixo e sem tremor fora das áreas cheias")
	expect(float(d["vinheta"]) <= 0.5, "uma só vinheta, mais fraca")
	expect(float(d["realidade"]["intervalo"][1]) >= 55.0, "a realidade no Subsolo: no mínimo a cada 55 s (antes 25)")
	var t: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/glitch/timeline.json"))
	var limpos := ["rgb_split", "h_tear", "spider_verse"]
	for w in t["windows"]:
		if String(w["act"]) in ["S1", "S2", "S3", "S4", "S6"]:
			expect(float(w["every"][0]) >= 11.0, "%s: janelas do glitch a cada 11 s ou mais" % w["act"])
			for fx in w["pick"]:
				expect(fx in limpos, "%s: só efeitos limpos (%s)" % [w["act"], fx])
	for a in t["acts"]:
		if String(a["id"]) in ["S1", "S2", "S3", "S4", "S6"]:
			expect(float(a["i"][1]) <= 0.5, "%s: intensidade até 0,5" % a["id"])
	expect(not t["events"].filter(func(e): return String(e["id"]).begins_with("s_pico_")).is_empty(), "os picos de spider_verse na chegada de cada área (a assinatura) ficam")


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		printerr("FALHOU: " + msg)
