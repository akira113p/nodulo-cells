extends SceneTree

# Sons do Windows 11, tema pixel e a janela arrastável (scripts/win11).

const Sons := preload("res://scripts/win11/win11_sons.gd")
const Tema := preload("res://scripts/win11/win11_tema.gd")
const Janela := preload("res://scripts/win11/win11_janela.gd")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	_sons()
	_tema()
	await _janela()
	Tema.esvaziar_cache()
	await create_timer(0.2).timeout
	if falhas > 0:
		push_error("WIN11_JANELA falhou: %d" % falhas)
		quit(1)
		return
	print("WIN11_JANELA ok")
	quit(0)


func _sons() -> void:
	expect(Sons.NOMES.size() == 14, "são 14 sons do Win11")
	for n in Sons.NOMES:
		expect(load("res://assets/audio/win11/%s.mp3" % n) is AudioStream, "som %s carrega" % n)
	var s: Node = Sons.new()
	root.add_child(s)
	s.tocar("default")
	s.tocar("nao_existe")
	s.queue_free()


func _tema() -> void:
	var img: Image = Tema.icone("pasta").get_image()
	expect(img.get_width() == 32 and img.get_height() == 32, "ícone 32x32")
	var algum := false
	for y in 32:
		for x in 32:
			if img.get_pixel(x, y).a > 0.0:
				algum = true
	expect(algum, "ícone tem pixels")
	for n in ["email", "explorador", "navegador", "bloco", "terminal", "pasta", "arquivo", "lixeira", "iniciar"]:
		expect(Tema.icone(n) != null, "ícone %s existe" % n)


func _clique(janela: Control, pos: Vector2, apertado: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = apertado
	e.position = pos
	e.global_position = janela.global_position + pos
	Input.parse_input_event(e)
	janela.get_node("Barra").gui_input.emit(e)


func _mover(janela: Control, pos: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = pos
	m.global_position = janela.global_position + pos
	m.button_mask = MOUSE_BUTTON_MASK_LEFT
	janela.get_node("Barra").gui_input.emit(m)


func _janela() -> void:
	var tela := Control.new()
	tela.size = Vector2(1280, 720)
	root.add_child(tela)
	var j: Control = Janela.new()
	j.titulo = "Teste"
	j.size = Vector2(400, 300)
	j.position = Vector2(100, 100)
	tela.add_child(j)
	j.abrir()
	await create_timer(0.25).timeout
	expect(j.scale == Vector2.ONE and j.modulate.a > 0.99, "abrir termina em escala 1 e opaca")

	var antes: Vector2 = j.position
	_clique(j, Vector2(20, 12), true)
	_mover(j, Vector2(120, 72))
	_clique(j, Vector2(120, 72), false)
	expect(j.position.is_equal_approx(antes + Vector2(100, 60)), "arrastar soma o deslocamento (%s)" % j.position)

	_clique(j, Vector2(20, 12), true)
	_mover(j, Vector2(-5000, -5000))
	_clique(j, Vector2(-5000, -5000), false)
	expect(j.position.y >= 0.0, "a barra nunca sai pelo topo (%s)" % j.position)
	expect(j.position.x + j.size.x >= 40.0 and j.position.x <= 1280.0 - 40.0, "a janela fica visível na horizontal")

	var min_ok := [false]
	j.minimizada.connect(func(_x): min_ok[0] = true)
	j.minimizar()
	await create_timer(0.3).timeout
	expect(not j.visible and min_ok[0], "minimizar esconde e avisa")
	j.restaurar()
	await create_timer(0.3).timeout
	expect(j.visible and j.scale == Vector2.ONE, "restaurar volta visível em escala 1")

	var fechou := [false]
	j.fechada.connect(func(_x): fechou[0] = true)
	j.fechar()
	await create_timer(0.3).timeout
	expect(fechou[0], "fechar emite fechada")
	expect(not is_instance_valid(j) or not j.is_inside_tree(), "fechar tira a janela da árvore")
	tela.queue_free()


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
