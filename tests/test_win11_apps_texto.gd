extends SceneTree

# Apps de texto do Win11: email (ler os 3 e responder o do RH) e bloco de notas.

const Email := preload("res://scripts/win11/win11_app_email.gd")
const Bloco := preload("res://scripts/win11/win11_app_bloco.gd")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var e: Control = Email.new()
	e.size = Vector2(600, 380)
	root.add_child(e)
	var emitidas := []
	e.tarefa_feita.connect(func(id): emitidas.append(id))
	expect(e.total() == 3, "3 emails")
	e.abrir_email(0)
	expect(e.responder(0, 0) == true and emitidas.is_empty(), "resposta certa antes de ler os 3 não conclui")
	e.abrir_email(1)
	e.abrir_email(2)
	expect(e.lidos() == 3, "3 emails lidos")
	expect(e.responder(0, 1) == false and emitidas.is_empty(), "resposta errada não conclui")
	expect(e.responder(0, 0) == true and emitidas == ["email"], "resposta certa depois de ler tudo conclui")
	e.responder(0, 0)
	expect(emitidas == ["email"], "conclui uma vez só")
	e.queue_free()

	var b: Control = Bloco.new()
	root.add_child(b)
	b.abrir_texto("confidencial.txt", "linha 1\nlinha 2")
	expect(b.nome_atual == "confidencial.txt" and b.texto_atual == "linha 1\nlinha 2", "bloco mostra o texto recebido")
	b.queue_free()
	await create_timer(0.3).timeout
	if falhas > 0:
		push_error("WIN11_APPS_TEXTO falhou: %d" % falhas)
		quit(1)
		return
	print("WIN11_APPS_TEXTO ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
