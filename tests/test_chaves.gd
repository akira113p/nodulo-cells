extends SceneTree
## As Três Chaves de Jogador Nº 1: a lógica de cada chave, o Ovo, o vilão e o aviso único no celular do RH.

const MAIN_SCENE := preload("res://scenes/main.tscn")
const Kpis := preload("res://scripts/regulatorias/kpis.gd")
const Chaves := preload("res://scripts/regulatorias/chaves.gd")
const Salvar := preload("res://scripts/sistema/salvar.gd")

var failures := 0


func _initialize() -> void:
	_logica()
	await _no_jogo()
	if failures == 0:
		print("CHAVES ok")
		quit(0)
	else:
		push_error("CHAVES failed: %d assertion(s)" % failures)
		quit(1)


func _logica() -> void:
	var cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/onboarding_config.json"))
	var k := Kpis.new()
	var e := Chaves.estado(k, cfg, {})
	expect(Chaves.total(e) == 0 and not Chaves.portal_aberto(e), "sem nada feito: nenhuma chave e portal fechado")
	for id in ["reg_cyber", "reg_lgpd", "reg_assedio", "reg_compliance"]:
		k.registrar_treino({"id": id, "acertos": 4, "total": 4, "medalha": "ouro", "nts": 5, "dia": 1})
	expect(not Chaves.estado(k, cfg, {})["conformidade"], "4 de 5 treinamentos ainda não abrem a Chave da Conformidade")
	k.registrar_treino({"id": "reg_fraude", "acertos": 4, "total": 4, "medalha": "ouro", "nts": 5, "dia": 1})
	expect(Chaves.estado(k, cfg, {})["conformidade"], "os 5 treinamentos abrem a Chave da Conformidade")
	for i in 3:
		k.registrar_conflito({"id": "c%d" % i, "medalha": "bronze", "tentativas": 1, "estresse": 10, "erros": 0, "habilidades": {}, "padrao": "x", "promessa": "p", "apoio": false, "jogadas": 3})
	expect(Chaves.estado(k, cfg, {})["conversa"], "3 chamados resolvidos abrem a Chave da Conversa")
	e = Chaves.estado(k, cfg, {"nucleo_salvo": true, "celula_dourada": true})
	expect(Chaves.total(e) == 3 and Chaves.portal_aberto(e) and e["ovo"], "as três chaves abrem o portal e o ovo conta à parte")
	expect(Chaves.mensagem("ovo", e).contains("Ovo") and Chaves.mensagem("nucleo", e).contains("Atalho de Onboarding"), "as mensagens citam o Ovo e o vilão")
	expect(Chaves.mensagem("conversa", Chaves.estado(k, cfg, {})).contains("Faltam 1 Chave "), "com duas chaves a mensagem diz que falta uma")


func _no_jogo() -> void:
	Salvar.caminho_atual = "user://save_inexistente_chaves.cfg"
	var game := MAIN_SCENE.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	var sis = game.sistema
	game.title_screen = null
	game.intro_active = false
	sis.jornada.iniciar()
	var antes: int = sis.jornada.mensagens.size()
	game.completed_missions["celula_dourada"] = true
	sis._checar_chaves()
	expect(sis.kpis.chaves_avisadas.has("ovo") and sis.jornada.mensagens.size() == antes + 1, "achar o Ovo manda uma mensagem do RH")
	sis._checar_chaves()
	expect(sis.jornada.mensagens.size() == antes + 1, "o aviso não se repete")
	game.completed_missions["nucleo_salvo"] = true
	sis._checar_chaves()
	expect(sis.kpis.chaves_avisadas.has("nucleo") and sis.jornada.mensagens.size() == antes + 2, "a Chave do Núcleo manda outra mensagem")
	var guil := {}
	for n in game.config["salas"][0]["npcs"]:
		if n["nome"] == "Guilhermina":
			guil = n
	var fala := ""
	for l in guil["dialogos"]:
		fala += String(l)
	expect(fala.contains("ATALHO DE ONBOARDING") and fala.contains("TRÊS CHAVES"), "a Guilhermina apresenta o vilão e as três chaves")
	game.queue_free()
	await process_frame


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
