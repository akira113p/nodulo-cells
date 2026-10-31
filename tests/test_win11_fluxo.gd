extends SceneTree

# Fluxo completo das 5 tarefas do notebook (Win11Desktop.montar): ligar, email, arquivos, intranet e setup.

const Desktop := preload("res://scripts/win11/win11_desktop.gd")
const Tema := preload("res://scripts/win11/win11_tema.gd")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _novo() -> Control:
	var d: Control = Desktop.new()
	d.size = Vector2(1280, 720)
	root.add_child(d)
	return d


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var conteudo = JSON.parse_string(FileAccess.get_file_as_string("res://data/win11_conteudo.json"))
	var d := _novo()
	d.montar(true)
	var ordem := []
	d.tarefa_feita.connect(func(id): ordem.append(id))
	expect(d.boot != null and d.boot.visible, "o boot cobre o desktop ao ligar")
	d.boot.botao_entrar.pressed.emit()
	await create_timer(0.5).timeout
	expect(d.feitas.get("ligar", false) and not d.tudo_feito(), "logon marca 'ligar'")

	var email = d.abrir_app("email").conteudo.get_child(0)
	for i in 3:
		email.abrir_email(i)
	email.responder(0, 0)
	expect(d.feitas.get("email", false) and not d.tudo_feito(), "email marcado")

	var expl = d.abrir_app("explorador").conteudo.get_child(0)
	for a in conteudo["arquivos"]:
		expl.mover(a["nome"], a["destino"])
	expect(d.feitas.get("arquivos", false) and not d.tudo_feito(), "arquivos marcado")

	var nav = d.abrir_app("navegador").conteudo.get_child(0)
	nav.ir("intranet.nodulo.local")
	nav.entrar(conteudo["intranet"]["usuario"], conteudo["intranet"]["senha"])
	expect(d.feitas.get("intranet", false) and not d.tudo_feito(), "intranet marcada")

	var term = d.abrir_app("terminal").conteudo.get_child(0)
	term.executar(conteudo["terminal"]["comando"])
	term.pular_animacao()
	expect(d.tudo_feito(), "a quinta tarefa completa o notebook")
	expect(ordem == ["ligar", "email", "arquivos", "intranet", "setup"], "ordem das tarefas: %s" % str(ordem))

	var paint = d.abrir_paint()
	expect(paint != null and paint.titulo == "Paint", "o ícone do Paint abre o aviso de acesso negado")
	var conf = d.abrir_confidencial()
	expect(conf != null, "confidencial.txt abre no bloco de notas")

	var est: Dictionary = d.estado()
	d.queue_free()
	await process_frame

	var d2 := _novo()
	d2.carregar(est)
	d2.montar(true)
	expect(d2.tudo_feito() and d2.feitas.size() == 5, "carregar restaura as 5 tarefas")
	expect(d2.boot == null or not is_instance_valid(d2.boot) or not d2.boot.visible, "sem boot depois de já ter ligado")
	expect(not d2.popups.agendado, "sem pop-ups agendados depois de já ter ligado")
	d2.queue_free()
	await process_frame
	await _fps_do_desktop()
	await _sem_vazamento()
	Tema.esvaziar_cache()
	await create_timer(0.3).timeout
	if falhas > 0:
		push_error("WIN11_FLUXO falhou: %d" % falhas)
		quit(1)
		return
	print("WIN11_FLUXO ok")
	quit(0)


func _fps_do_desktop() -> void:
	var d := _novo()
	d.montar(true)
	d.boot.botao_entrar.pressed.emit()
	await create_timer(0.5).timeout
	for id in ["email", "explorador", "terminal"]:
		d.abrir_app(id)
	await create_timer(0.4).timeout
	var t0 := Time.get_ticks_usec()
	for i in 120:
		await process_frame
	var ms := (Time.get_ticks_usec() - t0) / 1000.0 / 120.0
	expect(ms < 18.0, "o desktop com 3 janelas gasta %.2f ms por frame (limite 18)" % ms)
	d.queue_free()
	await process_frame


func _sem_vazamento() -> void:
	var antes := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	for i in 5:
		var d := _novo()
		d.montar(true)
		d.abrir_app("terminal")
		expect(get_nodes_in_group("win11").size() >= 2, "o desktop e as janelas estão no grupo win11 enquanto vivos")
		d.queue_free()
		await process_frame
	await process_frame
	expect(get_nodes_in_group("win11").is_empty(), "nenhum nó do desktop sobra no grupo win11 (%d)" % get_nodes_in_group("win11").size())
	var depois := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	expect(depois <= antes, "nenhum nó órfão novo (%d → %d)" % [antes, depois])


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
