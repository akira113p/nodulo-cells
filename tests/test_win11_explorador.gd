extends SceneTree

# Explorador de Arquivos do Win11: mover os 5 arquivos de Downloads para a pasta certa (drag and drop).

const Explorador := preload("res://scripts/win11/win11_app_explorador.gd")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _novo() -> Control:
	var e: Control = Explorador.new()
	e.size = Vector2(640, 380)
	root.add_child(e)
	return e


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var e := _novo()
	await process_frame
	await process_frame
	var emitidas := []
	e.tarefa_feita.connect(func(id): emitidas.append(id))
	expect(e.arquivos_em("Downloads").size() == 5, "Downloads começa com 5 arquivos")

	expect(e.mover("foto_cracha.png", "Contratos") == false and e.arquivos_em("Downloads").size() == 5, "pasta errada devolve o arquivo")
	var certos := {"contrato_estagio.pdf": "Contratos", "regras_da_casa.pdf": "Onboarding", "foto_cracha.png": "Fotos",
			"guia_do_dia1.docx": "Onboarding", "selfie_com_o_chefe.jpg": "Fotos"}
	var i := 0
	for nome in certos:
		expect(e.mover(nome, certos[nome]) == true, "mover %s para %s" % [nome, certos[nome]])
		i += 1
		expect(emitidas.is_empty() or i == 5, "só conclui no último")
	expect(e.arquivos_em("Downloads").is_empty() and emitidas == ["arquivos"], "Downloads vazio conclui uma vez")
	expect(e.arquivos_em("Fotos").size() == 2, "Fotos tem 2")
	e.queue_free()

	e = _novo()
	await process_frame
	await process_frame
	var tarefas := []
	e.tarefa_feita.connect(func(id): tarefas.append(id))
	var ic: Control = e.icone_de("foto_cracha.png")
	expect(ic != null, "ícone do arquivo existe")
	_arrastar(ic, e.botao_pasta("Fotos"))
	expect("foto_cracha.png" in e.arquivos_em("Fotos"), "arrastar até a pasta certa move")
	ic = e.icone_de("regras_da_casa.pdf")
	_arrastar(ic, e.botao_pasta("Contratos"))
	expect("regras_da_casa.pdf" in e.arquivos_em("Downloads"), "arrastar para a pasta errada devolve")
	ic = e.icone_de("regras_da_casa.pdf")
	_arrastar_para(ic, Vector2(5000, 5000))
	expect("regras_da_casa.pdf" in e.arquivos_em("Downloads"), "soltar fora de qualquer pasta devolve")
	e.queue_free()
	await create_timer(0.3).timeout
	if falhas > 0:
		push_error("WIN11_EXPLORADOR falhou: %d" % falhas)
		quit(1)
		return
	print("WIN11_EXPLORADOR ok")
	quit(0)


func _arrastar(ic: Control, alvo: Control) -> void:
	_arrastar_para(ic, alvo.global_position + alvo.size / 2.0)


func _arrastar_para(ic: Control, destino: Vector2) -> void:
	var ini := ic.global_position + Vector2(8, 8)
	var p := InputEventMouseButton.new()
	p.button_index = MOUSE_BUTTON_LEFT
	p.pressed = true
	p.position = Vector2(8, 8)
	p.global_position = ini
	ic.gui_input.emit(p)
	var m := InputEventMouseMotion.new()
	m.position = Vector2(8, 8)
	m.global_position = destino
	m.button_mask = MOUSE_BUTTON_MASK_LEFT
	ic.gui_input.emit(m)
	var r := InputEventMouseButton.new()
	r.button_index = MOUSE_BUTTON_LEFT
	r.pressed = false
	r.position = Vector2(8, 8)
	r.global_position = destino
	ic.gui_input.emit(r)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
