extends SceneTree

# As referências de outros universos espalhadas pelas áreas do Subsolo (SubsoloReferencias): 2 a 4 por área, mistura de
# universos, só assets extraídos pelo REA (Dark Souls: só texto), nada na câmara do Núcleo e o comportamento em jogo.

const Ref := preload("res://scripts/subsolo/subsolo_referencias.gd")
const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")
const Elenco := preload("res://scripts/subsolo/subsolo_elenco.gd")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var dados: Dictionary = Ref.carregar()
	var lista: Array = dados["referencias"]
	var ids_elenco := []
	for p in Elenco.carregar():
		ids_elenco.append(String(p["id"]))
	var universos := {}
	var vistos := {}
	for r in lista:
		expect(not vistos.has(r["id"]), "id único: %s" % r["id"])
		vistos[r["id"]] = true
		universos[r["universo"]] = true
		expect(String(r["tipo"]) in ["prop", "texto", "aparicao", "som"], "%s: tipo válido" % r["id"])
		var a: Dictionary = Mapa.area(String(r["area"]))
		expect(not a.is_empty(), "%s: a área existe" % r["id"])
		if a.is_empty():
			continue
		expect(float(r["x"]) >= 0.0 and float(r["x"]) <= float(a["largura"]), "%s: x dentro da área" % r["id"])
		if r.has("plataforma"):
			expect(int(r["plataforma"]) < (a["plataformas"] as Array).size(), "%s: plataforma existe" % r["id"])
		if String(r["area"]) == "final":
			expect(float(r["x"]) < Ref.DOOR_X - 60.0, "%s: nada passa da porta do Núcleo" % r["id"])
		if r.has("arquivo"):
			expect(load(String(r["arquivo"])) != null, "%s: o arquivo carrega" % r["id"])
			var pasta := String(r["arquivo"]).trim_prefix("res://assets/rea/").get_slice("/", 0)
			expect(String(r["arquivo"]).begins_with("res://assets/rea/") and FileAccess.file_exists("res://assets/rea/%s/REA_PROVENIENCIA.json" % pasta), "%s: vem do REA (%s)" % [r["id"], pasta])
		if String(r["tipo"]) == "aparicao":
			expect(String(r["personagem"]) in ids_elenco, "%s: personagem do elenco" % r["id"])
		if String(r["tipo"]) == "texto":
			expect(String(r["texto"]).length() > 3, "%s: tem texto" % r["id"])
		if String(r["universo"]) == "Dark Souls":
			expect(String(r["tipo"]) in ["texto", "som"] and not r.has("arquivo") or String(r["tipo"]) == "texto", "%s: Dark Souls só texto" % r["id"])
	for id in Mapa.carregar()["ordem"]:
		var da_area := lista.filter(func(r): return String(r["area"]) == String(id))
		var us := {}
		for r in da_area:
			us[r["universo"]] = true
		expect(da_area.size() >= 2 and da_area.size() <= 4, "%s: 2 a 4 referências (%d)" % [id, da_area.size()])
		expect(us.size() >= 3, "%s: mistura de pelo menos 3 universos (%d)" % [id, us.size()])
	for u in ["Dark Souls", "ULTRAKILL", "Minecraft", "GTA San Andreas", "Super Smash Flash 2", "Dead Cells"]:
		expect(universos.has(u), "%s aparece" % u)
	expect(String(dados["morte"]["texto"]) == "VOCÊ MORREU", "a morte tem o texto")

	await _jogo()
	Elenco.carregar()
	await create_timer(0.4).timeout
	if falhas > 0:
		push_error("SUBSOLO_REFERENCIAS falhou: %d" % falhas)
		quit(1)
		return
	print("SUBSOLO_REFERENCIAS ok")
	quit(0)


func _jogo() -> void:
	var n: Node2D = Ref.new()
	root.add_child(n)
	var tocados := []
	n.som_tocado.connect(func(id): tocados.append(id))
	n.area("antecamara")
	n.avancar(0.1, Vector2(20.0, 570.0))
	expect(n.alfa_de("ante_ssf2_kirby") == 0.0, "longe, a aparição não existe")
	for i in 30:
		n.avancar(0.1, Vector2(900.0, 570.0))
	expect(n.alfa_de("ante_ssf2_kirby") > 0.5, "perto, a aparição surge (%.2f)" % n.alfa_de("ante_ssf2_kirby"))
	for i in 20:
		n.avancar(0.1, Vector2(1480.0, 570.0))
	expect(n.gestos_de("ante_ssf2_kirby") == 1, "ao chegar nela, faz o gesto uma vez (%d)" % n.gestos_de("ante_ssf2_kirby"))
	for i in 60:
		n.avancar(0.1, Vector2(1750.0, 570.0))
	expect(n.alfa_de("ante_ssf2_kirby") == 0.0 and n.gestos_de("ante_ssf2_kirby") == 1, "depois que ele passa, ela some e não volta")
	n.avancar(0.1, Vector2(900.0, 570.0))
	expect(n.alfa_de("ante_ssf2_kirby") == 0.0, "e não volta")
	# som: uma vez ao passar do x
	n.area("corredor_racks")
	tocados.clear()
	n.avancar(0.1, Vector2(2000.0, 570.0))
	expect(tocados.is_empty(), "o som espera o ponto")
	n.avancar(0.1, Vector2(2320.0, 570.0))
	n.avancar(0.1, Vector2(2400.0, 570.0))
	expect(tocados == ["racks_uk_surto"], "o som toca uma vez (%s)" % str(tocados))
	n.area("corredor_racks")
	n.avancar(0.1, Vector2(2400.0, 570.0))
	expect(tocados.size() == 2, "entrar de novo na área rearma o som")
	# texto: aparece perto
	n.area("antecamara")
	n.avancar(0.1, Vector2(20.0, 570.0))
	var longe: float = n.alfa_de("ante_ds_escuridao")
	for i in 10:
		n.avancar(0.1, Vector2(380.0, 570.0))
	expect(n.alfa_de("ante_ds_escuridao") > longe and n.alfa_de("ante_ds_escuridao") > 0.8, "a mensagem acende quando ele chega")
	# a morte
	expect(not n.morrendo(), "sem morte no começo")
	n.morreu()
	expect(n.morrendo(), "VOCÊ MORREU aparece")
	for i in 40:
		n.avancar(0.1, Vector2(380.0, 570.0))
	expect(not n.morrendo(), "e some depois de uns segundos")
	n.queue_free()
	await process_frame


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
