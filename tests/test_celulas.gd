extends SceneTree

# As sete células (scripts/andares/celulas_logica.gd): acendem pelas missões, giram em volta do estagiário na despedida e o elenco
# desenha a órbita (SubsoloHomenagem.celulas) sem erro.

const Celulas := preload("res://scripts/andares/celulas_logica.gd")
const Homenagem := preload("res://scripts/subsolo/subsolo_homenagem.gd")
const Elenco := preload("res://scripts/subsolo/subsolo_elenco.gd")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var lista: Array = Celulas.lista()
	expect(lista.size() == 7, "sete células")
	var nenhuma: Array = Celulas.acesas(lista, {})
	expect(nenhuma.size() == 7 and not nenhuma.has(true), "sem missões, todas apagadas")
	var feitas := {"cracha_recepcao": true, "seguranca_aprovada": true}
	var ligadas: Array = Celulas.acesas(lista, feitas)
	expect(ligadas[0] == true and ligadas[3] == true and ligadas[1] == false, "acendem as dos andares concluídos")
	var cores: Array = Celulas.cores_acesas(lista, feitas)
	expect(cores.size() == 2 and cores[0] == Color.html(String(lista[0]["cor"])), "as cores seguem a ordem dos andares")
	var todas := {}
	for c in lista:
		todas[c["missao"]] = true
	expect(not Celulas.acesas(lista, todas).has(false), "com tudo concluído, todas acesas")
	var centro := Vector2(500, 400)
	for tempo in [0.0, 1.0, 7.5]:
		var pos: Array = Celulas.orbita(centro, tempo, 6)
		expect(pos.size() == 6, "seis posições na órbita")
		for p in pos:
			expect(absf(p.x - centro.x) <= 62.01 and absf(p.y - centro.y) <= 62.0 * 0.36 + 0.01, "a célula fica dentro da elipse")
	var a: Array = Celulas.orbita(centro, 0.0, 6)
	var b: Array = Celulas.orbita(centro, 2.0, 6)
	expect(a[0] != b[0], "a órbita gira com o tempo")
	expect(Celulas.orbita(centro, 1.0, 0).is_empty(), "sem células, sem órbita")

	var h: Node2D = Homenagem.new()
	root.add_child(h)
	h.montar(Elenco.carregar())
	h.celulas = Celulas.cores_acesas(lista, todas)
	h.modo("despedida")
	h.mostrar_todos()
	for i in 6:
		h.avancar(0.05, 2200.0, 570.0)
		h.queue_redraw()
		await process_frame
	expect(h.celulas.size() == 7, "a homenagem guarda as células que giram")
	h.modo("")
	h.queue_free()
	Elenco.carregar()  # solta as texturas e vozes do elenco (sem isso o Godot reclama de recursos em uso ao sair)
	await create_timer(0.3).timeout
	if falhas > 0:
		push_error("CELULAS falhou: %d" % falhas)
		quit(1)
		return
	print("CELULAS ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
