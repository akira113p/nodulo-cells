extends SceneTree

# O controle (scripts/sistema/controles.gd): botões e analógico viram as teclas que o jogo lê; o analógico tem histerese; duas fontes
# na mesma tecla não se soltam uma à outra; desligar ou desconectar solta tudo; as teclas injetadas chegam em Input.is_key_pressed.

const Controles := preload("res://scripts/sistema/controles.gd")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _botao(i: int, apertado: bool) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = i as JoyButton
	e.pressed = apertado
	return e


func _eixo(a: int, v: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = a as JoyAxis
	e.axis_value = v
	return e


func _run() -> void:
	var c: Node = Controles.new()
	root.add_child(c)
	await process_frame

	# botões
	expect(c.traduzir(_botao(JOY_BUTTON_A, true)) == [{"keycode": KEY_SPACE, "pressed": true}], "A aperta Espaço")
	expect(c.traduzir(_botao(JOY_BUTTON_A, false)) == [{"keycode": KEY_SPACE, "pressed": false}], "soltar A solta Espaço")
	expect(c.traduzir(_botao(JOY_BUTTON_X, true))[0]["keycode"] == KEY_E, "X é E")
	expect(c.traduzir(_botao(JOY_BUTTON_B, true))[0]["keycode"] == KEY_SHIFT, "B é Shift (rolar)")
	expect(c.traduzir(_botao(JOY_BUTTON_START, true))[0]["keycode"] == KEY_ESCAPE, "Start é Esc")
	var respostas: Array = []
	for b in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_Y, JOY_BUTTON_RIGHT_SHOULDER]:
		respostas.append(c.traduzir(_botao(b, true))[0]["keycode"])
	expect(respostas == [KEY_1, KEY_2, KEY_3], "LB, Y e RB respondem 1, 2 e 3")
	expect(c.traduzir(_botao(JOY_BUTTON_BACK, true)).is_empty(), "botão sem função não faz nada")
	c.traduzir(_botao(JOY_BUTTON_A, true))
	expect(c.traduzir(_botao(JOY_BUTTON_A, true)).is_empty(), "apertar de novo sem soltar não repete a tecla")
	c.soltar_tudo()
	# nenhuma tecla do controle é atalho de depuração
	for k in Controles.BOTOES.values():
		expect(not (int(k) in [KEY_B, KEY_L, KEY_J, KEY_F5, KEY_F1]), "o controle nunca aperta atalho de depuração (%d)" % int(k))

	# analógico com histerese
	expect(c.traduzir(_eixo(JOY_AXIS_LEFT_X, 0.2)).is_empty(), "analógico fraco não anda")
	expect(c.traduzir(_eixo(JOY_AXIS_LEFT_X, 0.6)) == [{"keycode": KEY_D, "pressed": true}], "analógico forte à direita aperta D")
	expect(c.traduzir(_eixo(JOY_AXIS_LEFT_X, 0.45)).is_empty() and c.segurando(KEY_D), "entre 0,3 e 0,5 continua apertado (sem tremer)")
	expect(c.traduzir(_eixo(JOY_AXIS_LEFT_X, 0.2)) == [{"keycode": KEY_D, "pressed": false}], "abaixo de 0,3 solta")
	var virada: Array = c.traduzir(_eixo(JOY_AXIS_LEFT_X, -0.9))
	expect(virada == [{"keycode": KEY_A, "pressed": true}], "esquerda aperta A")
	virada = c.traduzir(_eixo(JOY_AXIS_LEFT_X, 0.9))
	expect(virada.size() == 2 and virada[0] == {"keycode": KEY_A, "pressed": false} and virada[1] == {"keycode": KEY_D, "pressed": true}, "virar de lado solta A e aperta D")
	c.traduzir(_eixo(JOY_AXIS_LEFT_X, 0.0))
	expect(c.traduzir(_eixo(JOY_AXIS_LEFT_Y, -0.8))[0]["keycode"] == KEY_W and c.traduzir(_eixo(JOY_AXIS_LEFT_Y, 0.8)).size() == 2, "o eixo vertical é W e S")
	c.traduzir(_eixo(JOY_AXIS_LEFT_Y, 0.0))
	expect(c.traduzir(_eixo(JOY_AXIS_RIGHT_X, 1.0)).is_empty(), "o analógico direito não faz nada")

	# duas fontes na mesma tecla: direcional + analógico
	c.traduzir(_botao(JOY_BUTTON_DPAD_RIGHT, true))
	c.traduzir(_eixo(JOY_AXIS_LEFT_X, 0.9))
	expect(c.traduzir(_botao(JOY_BUTTON_DPAD_RIGHT, false)).is_empty() and c.segurando(KEY_D), "soltar o direcional não solta o D que o analógico segura")
	expect(c.traduzir(_eixo(JOY_AXIS_LEFT_X, 0.0)) == [{"keycode": KEY_D, "pressed": false}], "soltando as duas fontes, o D solta")

	# soltar tudo
	c.traduzir(_botao(JOY_BUTTON_A, true))
	c.traduzir(_eixo(JOY_AXIS_LEFT_X, -1.0))
	var soltas: Array = c.soltar_tudo()
	expect(soltas.size() == 2 and not c.segurando(KEY_SPACE) and not c.segurando(KEY_A), "soltar tudo solta as duas teclas")
	expect(c.soltar_tudo().is_empty(), "e depois não resta nada")

	# integração: as teclas chegam em Input.is_key_pressed, que é o que o jogador lê
	c._input(_eixo(JOY_AXIS_LEFT_X, 1.0))
	c._input(_botao(JOY_BUTTON_B, true))
	Input.flush_buffered_events()
	expect(Input.is_key_pressed(KEY_D) and Input.is_key_pressed(KEY_SHIFT), "analógico à direita e B: D e Shift apertados")
	c._input(_eixo(JOY_AXIS_LEFT_X, 0.0))
	c._input(_botao(JOY_BUTTON_B, false))
	Input.flush_buffered_events()
	expect(not Input.is_key_pressed(KEY_D) and not Input.is_key_pressed(KEY_SHIFT), "soltos, as teclas soltam")
	# desligar solta o que estava apertado e ignora o resto
	c._input(_eixo(JOY_AXIS_LEFT_X, -1.0))
	Input.flush_buffered_events()
	expect(Input.is_key_pressed(KEY_A), "A apertado pelo analógico")
	c.ligado = false
	Input.flush_buffered_events()
	expect(not Input.is_key_pressed(KEY_A), "desligar o controle solta as teclas")
	c._input(_eixo(JOY_AXIS_LEFT_X, 1.0))
	Input.flush_buffered_events()
	expect(not Input.is_key_pressed(KEY_D), "desligado, o controle é ignorado")
	# teclado de verdade passa direto
	var tec := InputEventKey.new()
	tec.keycode = KEY_D
	tec.pressed = true
	expect(c.traduzir(tec).is_empty(), "o teclado não é traduzido")
	c.queue_free()
	await create_timer(0.2).timeout
	if falhas > 0:
		push_error("CONTROLES falhou: %d" % falhas)
		quit(1)
		return
	print("CONTROLES ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		printerr("FALHOU: " + msg)
