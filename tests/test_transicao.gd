extends SceneTree

# A troca de gênero (scripts/sistema/transicao_genero.gd): a geometria do CRT encolhe até um ponto sem sair da tela, cada estilo dura menos
# de 0,8 s e avisa quando acaba; a luta do SSF2 espera o CRT fechar antes de começar.

const Transicao := preload("res://scripts/sistema/transicao_genero.gd")
const MAIN_SCENE := preload("res://scenes/main.tscn")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var tela := Vector2(1280, 720)
	var anterior := Rect2(Vector2.ZERO, tela).get_area() + 1.0
	for k in 21:
		var d: Dictionary = Transicao.area_crt(float(k) / 20.0, tela)
		var a: Rect2 = d["area"]
		expect(Rect2(Vector2.ZERO, tela).encloses(a), "a área do CRT fica dentro da tela (p=%.2f)" % (float(k) / 20.0))
		expect(a.get_area() <= anterior + 0.01, "a área do CRT só encolhe (p=%.2f)" % (float(k) / 20.0))
		anterior = a.get_area()
		expect(float(d["brilho"]) >= 0.0 and float(d["brilho"]) <= 1.0, "o brilho fica entre 0 e 1")
	expect(Transicao.area_crt(0.0, tela)["area"] == Rect2(Vector2.ZERO, tela), "no começo a tela inteira aparece")
	var fim: Rect2 = Transicao.area_crt(1.0, tela)["area"]
	expect(fim.size.x <= 3.01 and fim.size.y <= 3.01, "no fim sobra um ponto")
	for nome in Transicao.DURACAO:
		expect(float(Transicao.DURACAO[nome]) <= 0.8, "%s dura no máximo 0,8 s" % nome)

	var tr: CanvasLayer = Transicao.new()
	root.add_child(tr)
	await process_frame
	var avisos := [0]
	tr.terminou.connect(func(): avisos[0] += 1)
	tr.tocar("ficha")
	expect(tr.ativa(), "a transição começa ativa")
	for i in 60:
		tr._process(0.02)
	expect(not tr.ativa() and avisos[0] == 1, "acaba sozinha e avisa uma vez")
	tr.queue_free()

	# o mosaico da abertura (quarto 3D → escritório 2D): o bloco só diminui, de grande até 1 pixel, em no máximo 2 s
	var bloco: float = Transicao.bloco_mosaico(0.0)
	expect(bloco >= 32.0, "o mosaico começa com blocos grandes (%.0f px)" % bloco)
	for k in 21:
		var b: float = Transicao.bloco_mosaico(float(k) / 20.0)
		expect(b <= bloco + 0.001 and b >= 1.0, "o bloco só diminui (p=%.2f)" % (float(k) / 20.0))
		bloco = b
	expect(Transicao.bloco_mosaico(1.0) == 1.0 and Transicao.bloco_mosaico(5.0) == 1.0, "no fim a imagem está nítida")
	expect(float(Transicao.ABERTURA["mosaico"]) <= 2.0, "a abertura em mosaico leva no máximo 2 s")
	var mo: CanvasLayer = Transicao.new()
	root.add_child(mo)
	await process_frame
	var fim_mosaico := [0]
	mo.terminou.connect(func(): fim_mosaico[0] += 1)
	mo.tocar("mosaico")
	expect(mo.ativa() and mo._mosaico != null, "o mosaico põe o retângulo com o shader na tela")
	for i in 100:
		mo._process(0.02)
	expect(not mo.ativa() and mo._mosaico == null and fim_mosaico[0] == 1, "e o tira ao acabar, avisando uma vez")
	mo.tocar("mosaico")
	mo.tocar("mosaico")
	await process_frame
	expect(mo.get_children().filter(func(n): return n is ColorRect).size() == 1, "tocar de novo não deixa retângulo sobrando")
	mo.queue_free()

	# a luta do SSF2 espera o CRT
	var game: Node = MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	var ssf2 = game.ssf2_andar
	expect(ssf2.CORTE_SEGUNDOS >= 0.7, "o corte para a luta dura o suficiente para o CRT fechar (%.2f s)" % ssf2.CORTE_SEGUNDOS)
	game.queue_free()
	await create_timer(0.5).timeout
	if falhas > 0:
		push_error("TRANSICAO falhou: %d" % falhas)
		quit(1)
		return
	print("TRANSICAO ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
