extends SceneTree

# Desktop do Win11: registro/abertura de apps, barra de tarefas, menu iniciar e tarefas (scripts/win11).

const Desktop := preload("res://scripts/win11/win11_desktop.gd")
const Tema := preload("res://scripts/win11/win11_tema.gd")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var d: Control = Desktop.new()
	d.size = Vector2(1280, 720)
	root.add_child(d)
	await process_frame
	var criados := [0]
	for id in ["a", "b"]:
		d.registrar_app(id, "App " + id, "pasta", func():
			criados[0] += 1
			var c := Control.new()
			c.custom_minimum_size = Vector2(200, 100)
			return c)
	expect(d.barra.botoes.size() == 2, "a barra mostra 2 ícones (%d)" % d.barra.botoes.size())

	var j1 = d.abrir_app("a")
	var j2 = d.abrir_app("a")
	expect(j1 != null and j1 == j2 and d.janelas().size() == 1 and criados[0] == 1, "app aberto não abre duas vezes")
	expect(d.barra.ativo("a") and not d.barra.ativo("b"), "só o app aberto fica ativo na barra")

	d.barra.app_clicado.emit("a")
	await create_timer(0.35).timeout
	expect(not j1.visible, "clicar na barra com a janela aberta minimiza")
	d.barra.app_clicado.emit("a")
	await create_timer(0.35).timeout
	expect(j1.visible, "clicar na barra com a janela minimizada restaura")

	j1.fechar()
	await create_timer(0.3).timeout
	expect(d.janelas().is_empty() and not d.barra.ativo("a"), "fechar tira a janela e o destaque da barra")
	var j3 = d.abrir_app("a")
	expect(j3 != null and criados[0] == 2, "depois de fechar, abre de novo")

	d.menu.abrir()
	await create_timer(0.25).timeout
	expect(d.menu.aberto, "menu iniciar abre")
	var achados: Array = d.menu.buscar("teste")
	expect(not achados.is_empty() and String(achados[0]).contains("Bing"), "busca sugere Bing primeiro")
	d.menu.fechar()
	await create_timer(0.25).timeout
	expect(not d.menu.aberto, "menu iniciar fecha")

	var feitas := []
	d.tarefa_feita.connect(func(id): feitas.append(id))
	d.marcar("email")
	d.marcar("email")
	expect(feitas == ["email"] and d.feitas.get("email", false), "marcar emite uma vez só")

	var pediu := [false]
	d.fechar_pedido.connect(func(): pediu[0] = true)
	d.menu.desligar_pedido.emit()
	expect(pediu[0], "desligar no menu pede para fechar o desktop")

	var r := RegEx.new()
	r.compile("^\\d\\d:\\d\\d$")
	expect(r.search(d.barra.relogio.text) != null, "relógio mostra HH:MM (%s)" % d.barra.relogio.text)

	d.queue_free()
	await process_frame
	Tema.esvaziar_cache()
	await create_timer(0.2).timeout
	if falhas > 0:
		push_error("WIN11_DESKTOP falhou: %d" % falhas)
		quit(1)
		return
	print("WIN11_DESKTOP ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
