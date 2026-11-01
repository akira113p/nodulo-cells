extends SceneTree

# O certificado de efetivação (scripts/sistema/certificado.gd): a data sai no formato dia/mês/ano, o conteúdo conta as células e as respostas
# certas do jogo, o desenho roda inteiro sem erro e, sem janela, não tenta gravar nada.

const Certificado := preload("res://scripts/sistema/certificado.gd")
const Celulas := preload("res://scripts/andares/celulas_logica.gd")
const MAIN_SCENE := preload("res://scenes/main.tscn")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	expect(Certificado.data_texto({"day": 1, "month": 11, "year": 2026}) == "01/11/2026", "a data tem dois dígitos no dia e no mês")
	expect(Certificado.data_texto({"day": 25, "month": 12, "year": 2027}) == "25/12/2027", "e o ano inteiro")

	var game: Node = MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	var lista := Celulas.lista()
	expect(lista.size() == 7, "são sete células")

	# o jogo inteiro concluído
	game.completed_missions = {}
	for c in lista:
		game.completed_missions[String(c["missao"])] = true
	game.andares.feitos = {"seguranca": {"acertos": 3, "total": 4}, "crise": {"acertos": 5, "total": 6}, "gabinete": {"acertos": 4, "total": 5}}
	var d: Dictionary = Certificado.conteudo(game)
	expect(d["celulas"] == 7 and d["celulas_total"] == 7, "sete células de sete")
	expect(d["acertos"] == 12 and d["total"] == 15, "12 respostas certas de 15 nos três desafios")
	expect(d["desafios"].size() == 3 and d["desafios"][0]["nome"] == "Triagem de phishing" and d["desafios"][2]["nome"] == "Duelo do Colecionador", "os desafios saem na ordem dos andares")
	expect(d["emblema"].size() == 7 and d["emblema"].all(func(e): return bool(e["acesa"])), "o emblema tem as sete células acesas")
	var re := RegEx.new()
	re.compile("^\\d{2}/\\d{2}/\\d{4}$")
	expect(re.search(String(d["data"])) != null, "a data é dd/mm/aaaa (%s)" % String(d["data"]))

	# jogo pela metade: só o que foi feito conta
	game.completed_missions = {String(lista[0]["missao"]): true, String(lista[1]["missao"]): true}
	game.andares.feitos = {}
	var meio: Dictionary = Certificado.conteudo(game)
	expect(meio["celulas"] == 2 and meio["total"] == 0 and meio["desafios"].is_empty(), "com duas células e nenhum desafio, o certificado diz isso")
	expect(meio["emblema"].filter(func(e): return bool(e["acesa"])).size() == 2, "e o emblema só acende duas")

	# o desenho roda inteiro (pelo sinal draw) com os dois conteúdos
	for conteudo in [d, meio]:
		var feito := [false]
		var tela := Node2D.new()
		tela.draw.connect(func():
			Certificado.desenhar(tela, conteudo)
			feito[0] = true)
		root.add_child(tela)
		for i in 2:
			await process_frame
		expect(feito[0], "o desenho do certificado roda sem erro")
		tela.queue_free()

	# sem janela não grava nada (com janela, a foto é feita por tools/sistema/foto_certificado.gd, que não mexe na pasta Imagens)
	if DisplayServer.get_name() == "headless":
		var gerou: bool = await Certificado.gerar(game, game)
		expect(not gerou, "sem janela, não gera")
	game.queue_free()
	await create_timer(0.4).timeout
	if falhas > 0:
		push_error("CERTIFICADO falhou: %d" % falhas)
		quit(1)
		return
	print("CERTIFICADO ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		printerr("FALHOU: " + msg)
