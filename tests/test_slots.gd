extends SceneTree

# Os 3 slots de save (scripts/sistema/salvar.gd + painel_slots.gd): caminhos, resumo do cartão, migração do save antigo (só uma vez e sem
# sobrescrever), e a tela: A/D escolhem, Enter num slot vazio começa jogo novo, num cheio abre Continuar/Apagar, apagar pede confirmação.
# Usa arquivos temporários em user://, nunca os saves de quem joga.

const Salvar := preload("res://scripts/sistema/salvar.gd")
const Painel := preload("res://scripts/sistema/painel_slots.gd")
const T := ["user://t_slot_1.cfg", "user://t_slot_2.cfg", "user://t_slot_3.cfg"]

var falhas := 0
var novo_pedido := 0
var continuar_pedido := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for c in T:
		Salvar.apagar(c)
	expect(Salvar.caminho_do_slot(1) == "user://save_1.cfg" and Salvar.caminho_do_slot(3) == "user://save_3.cfg" and Salvar.caminho_do_slot(9) == "user://save_3.cfg", "os slots são save_1 a save_3")
	var antes := Salvar.caminho_atual
	var slot_antes := Salvar.slot_atual
	Salvar.usar_slot(2)
	expect(Salvar.slot_atual == 2 and Salvar.caminho_atual == "user://save_2.cfg", "usar_slot muda o arquivo em uso")
	Salvar.slot_atual = slot_antes
	Salvar.caminho_atual = antes
	expect(Salvar.formatar_data("2026-11-02T12:23:38") == "02/11 12:23" and Salvar.formatar_data("") == "" and Salvar.formatar_data("lixo") == "", "a data do cartão")
	var salas := [{"id": "gabinete", "nome": "Diretoria", "andar_nome": "5º andar"}, {"id": "saguao", "nome": "Recepção", "andar_nome": "Térreo"}]
	var r: Dictionary = Salvar.resumo({"sala": "gabinete", "missoes": ["a", "b", "c"], "quando": "2026-11-02T12:23:38"}, salas, 8)
	expect(r["sala"] == "Diretoria" and r["andar"] == "5º andar" and r["missoes"] == 3 and r["total"] == 8 and r["quando"] == "02/11 12:23", "o resumo do cartão")
	expect(Salvar.resumo({"sala": "x", "missoes": range(20)}, salas, 8)["missoes"] == 8, "as missões nunca passam do total")
	var d := _save("gabinete", 6)
	# migração do save antigo
	expect(Salvar.gravar(d, "user://t_antigo.cfg") and not Salvar.migrar_antigo("user://t_antigo.cfg", T[0]) == false, "o save antigo vira o slot 1")
	expect(Salvar.existe(T[0]) and not FileAccess.file_exists("user://t_antigo.cfg"), "e o arquivo antigo some")
	Salvar.gravar(_save("saguao", 1), "user://t_antigo.cfg")
	expect(not Salvar.migrar_antigo("user://t_antigo.cfg", T[0]) and String(Salvar.ler(T[0])["sala"]) == "gabinete", "um slot 1 que já existe nunca é sobrescrito")
	Salvar.apagar("user://t_antigo.cfg")
	expect(not Salvar.migrar_antigo("user://t_nada.cfg", T[1]), "sem save antigo, nada a migrar")
	# a tela
	var p: Node = Painel.new()
	p.salas = salas
	p.caminhos = T.duplicate()
	root.add_child(p)
	await process_frame
	p.novo.connect(func(n): novo_pedido = n)
	p.continuar.connect(func(n): continuar_pedido = n)
	expect(not p.vazio(0) and p.vazio(1) and p.vazio(2), "o slot 1 está cheio e os outros vazios")
	await _tecla(p, KEY_D)
	expect(p.sel == 1, "D vai para o slot 2")
	await _tecla(p, KEY_ENTER)
	expect(novo_pedido == 2 and p.estado == "slots", "Enter num slot vazio começa jogo novo nele")
	await _tecla(p, KEY_A)
	await _tecla(p, KEY_ENTER)
	expect(p.estado == "acao" and p.acao == 0, "Enter num slot cheio abre Continuar / Apagar, com Continuar marcado")
	await _tecla(p, KEY_ENTER)
	expect(continuar_pedido == 1, "Enter em Continuar pede o slot 1")
	await _tecla(p, KEY_S)
	await _tecla(p, KEY_ENTER)
	expect(p.estado == "confirmar" and Salvar.existe(T[0]), "Apagar pede confirmação e ainda não apaga")
	await _tecla(p, KEY_ESCAPE)
	expect(p.estado == "acao" and Salvar.existe(T[0]), "Esc cancela a confirmação")
	await _tecla(p, KEY_ENTER)
	await _tecla(p, KEY_ENTER)
	expect(not Salvar.existe(T[0]) and p.vazio(0) and p.estado == "slots", "confirmar apaga o slot")
	var fechou := [false]
	p.fechado.connect(func(): fechou[0] = true)
	await _tecla(p, KEY_ESCAPE)
	expect(fechou[0], "Esc na lista fecha a tela")
	for c in T:
		Salvar.apagar(c)
	if falhas > 0:
		push_error("SLOTS falhou: %d" % falhas)
		quit(1)
		return
	print("SLOTS ok")
	quit(0)


func _save(sala: String, missoes: int) -> Dictionary:
	var m: Array = []
	for i in missoes:
		m.append("m%d" % i)
	return {"versao": 1, "sala": sala, "missoes": m, "itens": [], "dossies": 0, "nivel_cpu": {}, "bonus": {}, "desafios": {}, "visitados": [], "quando": "2026-11-02T12:23:38"}


func _tecla(p: Node, code: int) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	p._input(e)
	await process_frame


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		printerr("FALHOU: " + msg)
