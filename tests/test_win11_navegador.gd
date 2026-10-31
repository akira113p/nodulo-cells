extends SceneTree

# Navegador do Win11: intranet fake com login (tarefa "intranet"), 404, Bing e a página secreta do Forja.

const Navegador := preload("res://scripts/win11/win11_app_navegador.gd")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var n: Control = Navegador.new()
	n.size = Vector2(640, 380)
	root.add_child(n)
	var emitidas := []
	n.tarefa_feita.connect(func(id): emitidas.append(id))
	expect(n.ir("nodulo.local") == "inicio", "início")
	expect(n.ir("intranet.nodulo.local") == "login", "intranet pede login")
	expect(n.ir("https://www.bing.com") == "bing", "bing")
	expect(n.ir("nodulo.local/forja") == "secreto", "página secreta do Forja")
	expect(n.ir("qualquercoisa.com") == "erro404", "404")
	expect(n.ir("  INTRANET.nodulo.local  ") == "login", "normaliza espaços e maiúsculas")
	expect(n.entrar("estagiario", "errada") == false and emitidas.is_empty(), "senha errada não entra")
	expect(n.entrar("estagiario", "cafe123") == true and emitidas == ["intranet"], "senha certa entra e conclui")
	expect(n.pagina_atual == "intranet", "mostra a intranet depois do login")
	n.entrar("estagiario", "cafe123")
	expect(emitidas == ["intranet"], "conclui uma vez só")
	n.ir("nodulo.local")
	expect(n.entrar("estagiario", "cafe123") == false or emitidas == ["intranet"], "fora da tela de login não conclui de novo")
	n.queue_free()
	await create_timer(0.3).timeout
	if falhas > 0:
		push_error("WIN11_NAVEGADOR falhou: %d" % falhas)
		quit(1)
		return
	print("WIN11_NAVEGADOR ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
