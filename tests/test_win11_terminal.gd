extends SceneTree

# Terminal do Win11: comandos do cmd, o setup do onboarding (tarefa "setup") e o histórico.

const Terminal := preload("res://scripts/win11/win11_app_terminal.gd")
const COMANDO := "nodulo setup --dia1"

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var t: Control = Terminal.new()
	t.size = Vector2(640, 380)
	root.add_child(t)
	var emitidas := []
	t.tarefa_feita.connect(func(id): emitidas.append(id))

	t.executar("help")
	expect(_tem(t, COMANDO), "help lista o comando do setup")
	t.executar("foo")
	expect(_tem(t, "'foo' não é reconhecido como um comando interno"), "comando desconhecido imprime a mensagem do cmd")
	t.executar("whoami")
	expect(_tem(t, "nodulo\\estagiario"), "whoami")
	t.executar("cls")
	expect(t.linhas().is_empty(), "cls limpa a tela")

	t.executar(COMANDO)
	expect(t.ocupado and emitidas.is_empty(), "durante o setup fica ocupado e ainda não concluiu")
	var antes: int = t.linhas().size()
	t.executar("whoami")
	expect(t.linhas().size() == antes, "entrada ignorada enquanto ocupado")
	t.pular_animacao()
	expect(emitidas == ["setup"] and not t.ocupado, "terminar o setup conclui uma vez")
	expect(_conta(t, "Ambiente pronto!") == 1, "Ambiente pronto! aparece uma vez")
	t.executar("  NODULO   setup --DIA1 ")
	t.pular_animacao()
	expect(emitidas == ["setup"], "rodar de novo não conclui de novo")

	t.executar("whoami")
	t.executar("dir")
	expect(t.historico_anterior() == "dir" and t.historico_anterior() == "whoami", "seta para cima volta no histórico")
	expect(t.historico_proximo() == "dir", "seta para baixo avança")
	t.queue_free()
	await create_timer(0.3).timeout
	if falhas > 0:
		push_error("WIN11_TERMINAL falhou: %d" % falhas)
		quit(1)
		return
	print("WIN11_TERMINAL ok")
	quit(0)


func _tem(t: Control, trecho: String) -> bool:
	return _conta(t, trecho) > 0


func _conta(t: Control, trecho: String) -> int:
	var n := 0
	for l in t.linhas():
		if String(l).contains(trecho):
			n += 1
	return n


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
