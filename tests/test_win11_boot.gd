extends SceneTree

# Boot/logon do Win11, pop-ups de humor e o conteúdo dos apps (data/win11_conteudo.json).

const Desktop := preload("res://scripts/win11/win11_desktop.gd")
const Boot := preload("res://scripts/win11/win11_boot.gd")
const Popups := preload("res://scripts/win11/win11_popups.gd")
const Tema := preload("res://scripts/win11/win11_tema.gd")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	_conteudo()
	await _boot()
	await _popups()
	Tema.esvaziar_cache()
	await create_timer(0.2).timeout
	if falhas > 0:
		push_error("WIN11_BOOT falhou: %d" % falhas)
		quit(1)
		return
	print("WIN11_BOOT ok")
	quit(0)


func _conteudo() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/win11_conteudo.json"))
	expect(d is Dictionary, "o JSON de conteúdo carrega")
	if not d is Dictionary:
		return
	expect((d["emails"] as Array).size() == 3, "3 emails")
	for e in d["emails"]:
		expect((e["respostas"] as Array).size() == 3 and int(e["resposta_certa"]) in [0, 1, 2], "email %s tem 3 respostas e a certa" % e["id"])
	expect(String(d["emails"][1]["corpo"]).contains("intranet.nodulo.local"), "o email 2 traz a URL da intranet")
	expect(String(d["emails"][1]["corpo"]).contains(String(d["intranet"]["senha"])), "o email 2 traz a senha provisória")
	expect((d["arquivos"] as Array).size() == 5, "5 arquivos em Downloads")
	for a in d["arquivos"]:
		expect(a["destino"] in ["Onboarding", "Contratos", "Fotos"], "destino válido para %s" % a["nome"])
	expect(String(d["terminal"]["comando"]) != "" and (d["terminal"]["saida"] as Array).size() >= 4, "terminal tem comando e saída")
	expect(String(d["confidencial"]) != "", "confidencial.txt tem texto")


func _boot() -> void:
	var tela := Control.new()
	tela.size = Vector2(1280, 720)
	root.add_child(tela)
	var b: Control = Boot.new()
	tela.add_child(b)
	var pronto := [false]
	b.pronto.connect(func(): pronto[0] = true)
	b.iniciar(true)
	await create_timer(0.1).timeout
	expect(not b.concluido and not pronto[0], "antes do clique de logon não concluiu")
	b.botao_entrar.pressed.emit()
	await create_timer(0.5).timeout
	expect(b.concluido and pronto[0], "logon conclui e emite pronto")
	tela.queue_free()


func _popups() -> void:
	var d: Control = Desktop.new()
	d.size = Vector2(1280, 720)
	root.add_child(d)
	var p: Node = Popups.new()
	d.add_child(p)
	p.agendar(d)
	var j = p.disparar("antivirus")
	expect(j != null and j.visible and d.camada_janelas.is_ancestor_of(j), "antivírus aparece dentro do desktop")
	var j2 = p.disparar("antivirus")
	expect(d.camada_janelas.get_child_count() == 1 and j2 == j, "o mesmo pop-up não duplica")
	j.fechar()
	await create_timer(0.3).timeout
	expect(d.camada_janelas.get_child_count() == 0, "fechar remove o pop-up")
	expect(p.disparar("antivirus") == null, "pop-up já visto não volta")
	expect(p.disparar("teams") != null and p.disparar("office") != null, "teams e office aparecem")
	expect(p.abrir_paint_negado() != null, "paint: acesso negado")
	d.queue_free()
	await process_frame


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
