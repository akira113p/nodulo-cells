extends SceneTree

# O save, as opções e a pausa (scripts/sistema/): ida e volta do save, arquivo ausente/corrompido/de outra versão, o final que não é
# salvo no meio, o autosave, o menu com Continuar, as opções (volumes e persistência) e a pausa (quando abre e quando não).

const Salvar := preload("res://scripts/sistema/salvar.gd")
const Opcoes := preload("res://scripts/sistema/opcoes.gd")
const Barramentos := preload("res://scripts/sistema/barramentos.gd")
const PausaTela := preload("res://scripts/sistema/pausa.gd")
const MAIN_SCENE := preload("res://scenes/main.tscn")
const SAVE := "user://save_teste.cfg"
const OPC := "user://opcoes_teste.cfg"

var falhas := 0
var game: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	_puro()
	game = MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	Salvar.caminho_atual = SAVE
	game.sistema.caminho_opcoes = OPC
	for secao in ["_ida_e_volta", "_final_nao_salva", "_autosave", "_pausa", "_reiniciar_andar"]:
		var r = await call(secao)
		if r != true:
			expect(false, "seção %s não terminou (erro de script?)" % secao)
	Salvar.caminho_atual = Salvar.CAMINHO
	for caminho in [SAVE, OPC, "user://x1.cfg", "user://x2.cfg"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(caminho))
	game.queue_free()
	await create_timer(0.3).timeout
	if falhas > 0:
		push_error("SALVAR falhou: %d" % falhas)
		quit(1)
		return
	print("SALVAR ok")
	quit(0)


## "Reiniciar andar" zera só as missões, os itens e o desafio do andar atual (aqui o Open Space), não os de outros andares.
func _reiniciar_andar() -> bool:
	game.completed_missions = {"cracha_recepcao": true, "dossies_cultura": true, "notebook_configurado": true, "chamados_resolvidos": true,
		"reg_lgpd": true, "celula_dourada": true}
	game.collected_items = {}
	game.dossies_coletados = 0
	var salas: Array = game.config.get("salas", [])
	var idx := 1  # salao
	expect(String(salas[idx]["id"]) == "salao", "a sala 1 é o Open Space")
	for item in salas[idx].get("itens", []):
		game.collected_items[String(item["id"])] = true
		if String(item.get("tipo", "")) in ["dossie", "dossie_raro", "livro_manual"]:
			game.dossies_coletados += 1
	game.collected_items["item_de_outro_andar"] = true
	game.andares.feitos["salao"] = {"bonus": 1}
	game.andares.feitos["seguranca"] = {"bonus": 2}
	game.sistema.kpis.conflitos["x"] = {}
	game.load_room(idx, 200.0)
	game.sistema.reiniciar_andar()
	for m in salas[idx].get("missoes", []):
		expect(not game.completed_missions.has(String(m)), "a missão %s do andar foi zerada" % m)
	expect(game.completed_missions.has("cracha_recepcao") and game.completed_missions.has("celula_dourada"), "as missões de outros andares ficam")
	expect(game.dossies_coletados == 0, "os pergaminhos do andar voltam (%d)" % game.dossies_coletados)
	expect(game.collected_items.has("item_de_outro_andar"), "o item de outro andar continua coletado")
	for item in salas[idx].get("itens", []):
		expect(not game.collected_items.has(String(item["id"])), "o item %s do andar voltou" % item["id"])
	expect(not game.andares.feitos.has("salao") and game.andares.feitos.has("seguranca"), "o desafio do andar zera e o dos outros fica")
	expect(game.sistema.kpis.conflitos.is_empty(), "os chamados do Open Space zeraram")
	expect(game.current_room_idx == idx, "continua no mesmo andar")
	return true


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)


func _sala(id: String) -> int:
	for i in game.config["salas"].size():
		if String(game.config["salas"][i].get("id", "")) == id:
			return i
	return -1


func _tecla(k: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = true
	root.push_input(ev)
	var solta := ev.duplicate() as InputEventKey
	solta.pressed = false
	root.push_input(solta)


func _puro() -> void:
	expect(Salvar.itens_do_menu(false) == ["Jogar", "Opções", "Metodologia", "Créditos", "Sair"] and Salvar.itens_do_menu(true) == Salvar.itens_do_menu(false), "o menu é o mesmo com ou sem save: Jogar abre os slots")
	expect(Salvar.ler("user://nao_existe.cfg").is_empty() and not Salvar.existe("user://nao_existe.cfg"), "arquivo ausente: sem save")
	# corrompido e de outra versão
	var f := FileAccess.open("user://x1.cfg", FileAccess.WRITE)
	f.store_string("isto nao e um save {{{")
	f.close()
	expect(Salvar.ler("user://x1.cfg").is_empty(), "arquivo corrompido: sem save, sem erro")
	var velho := {"versao": 0, "sala": "saguao", "missoes": [], "itens": [], "visitados": [], "nivel_cpu": {}, "bonus": {}, "desafios": {}}
	Salvar.gravar(velho, "user://x2.cfg")
	expect(Salvar.ler("user://x2.cfg").is_empty(), "versão antiga: sem save")
	expect(not Salvar.valido({"versao": 1}), "faltando campos: inválido")
	# opções
	var d: Dictionary = Opcoes.ler("user://nao_existe.cfg")
	expect(d == Opcoes.PADRAO, "sem arquivo, as opções são o padrão")
	d["musica"] = 0.3
	d["geral"] = 7.0
	d["tela_cheia"] = true
	Opcoes.gravar(d, OPC)
	var lida: Dictionary = Opcoes.ler(OPC)
	expect(is_equal_approx(float(lida["musica"]), 0.3) and float(lida["geral"]) == 1.0 and bool(lida["tela_cheia"]), "as opções voltam do arquivo, com o volume limitado a 1")
	Opcoes.aplicar({"geral": 1.0, "musica": 0.0, "efeitos": 0.5, "tela_cheia": false, "reduzir_efeitos": false})
	expect(Barramentos.volume(Barramentos.MUSICA) == 0.0 and absf(Barramentos.volume(Barramentos.EFEITOS) - 0.5) < 0.01, "volume 0 é mudo e 0,5 é metade")
	Opcoes.aplicar(Opcoes.PADRAO)
	# a pausa
	var livre := {"desafio": "fora"}
	expect(PausaTela.pode_abrir(livre), "com nada aberto, pode pausar")
	for chave in ["dialogo", "quiz", "luta", "notebook", "elevador", "final", "abertura", "cena", "banner", "pausado"]:
		expect(not PausaTela.pode_abrir({chave: true, "desafio": "fora"}), "com %s aberto, não pausa" % chave)
	expect(not PausaTela.pode_abrir({"desafio": "triagem"}), "durante um desafio, não pausa")


func _ida_e_volta() -> bool:
	game.completed_missions = {"cracha_recepcao": true, "notebook_configurado": true}
	game.collected_items = {"dossie_cultura": true}
	game.dossies_coletados = 2
	game.ssf2_andar.nivel_atual["seguranca"] = 3
	game.ssf2_andar.bonus_por_andar["seguranca"] = 2
	game.andares.feitos["seguranca"] = {"bonus": 2, "acertos": 6, "total": 6, "andar": "seguranca"}
	game.load_room(_sala("laboratorio"), 200.0)
	expect(game.sistema.salvar_agora(), "grava o save")
	var d: Dictionary = Salvar.ler()
	expect(d["sala"] == "laboratorio" and "cracha_recepcao" in d["missoes"] and "dossie_cultura" in d["itens"] and int(d["dossies"]) == 2, "o save tem andar, missões, itens e pergaminhos")
	# bagunça o jogo e carrega
	game.completed_missions = {}
	game.collected_items = {}
	game.dossies_coletados = 0
	game.ssf2_andar.nivel_atual["seguranca"] = 5
	game.ssf2_andar.bonus_por_andar = {}
	game.andares.feitos = {}
	game.load_room(0, 140.0)
	Salvar.aplicar(game, Salvar.ler())
	expect(game.completed_missions.has("notebook_configurado") and game.collected_items.has("dossie_cultura") and game.dossies_coletados == 2, "carregar devolve missões, itens e pergaminhos")
	expect(game.current_room_idx == _sala("laboratorio"), "carregar leva ao andar salvo")
	expect(int(game.ssf2_andar.nivel_atual["seguranca"]) == 3 and int(game.ssf2_andar.bonus_por_andar["seguranca"]) == 2, "e o nível do computador e o bônus")
	expect(game.andares.feitos.has("seguranca"), "e os desafios feitos")
	return true


func _final_nao_salva() -> bool:
	var d := Salvar.capturar(game)
	d["missoes"].append("aprovacao_diretor")
	d["sala"] = "datacenter"
	Salvar.aplicar(game, d)
	expect(not game.completed_missions.has("aprovacao_diretor"), "diretor aprovou mas o Núcleo não foi salvo: a aprovação é desfeita")
	expect(game.current_room_idx == _sala("gabinete"), "um save do Data Center volta para a Diretoria")
	d["missoes"].append("nucleo_salvo")
	Salvar.aplicar(game, d)
	expect(game.completed_missions.has("aprovacao_diretor"), "com o Núcleo salvo, a aprovação fica")
	return true


func _autosave() -> bool:
	Salvar.apagar()
	game.sistema.autosave_ativo = true
	game.completed_missions = {}
	game.collected_items = {}
	game.load_room(0, 140.0)
	await process_frame
	await process_frame
	expect(not Salvar.existe(), "o começo do jogo não vale um save")
	game.completed_missions["cracha_recepcao"] = true
	await process_frame
	await process_frame
	expect(Salvar.existe() and "cracha_recepcao" in Salvar.ler()["missoes"], "concluir uma missão salva sozinho")
	game.load_room(_sala("salao"), 230.0)
	await process_frame
	await process_frame
	expect(Salvar.ler()["sala"] == "salao", "chegar num andar salva")
	# o Data Center não salva
	Salvar.apagar()
	game.load_room(_sala("datacenter"), 170.0)
	await process_frame
	await process_frame
	expect(not Salvar.existe(), "no Data Center não salva")
	game.sistema.autosave_ativo = false
	return true


func _pausa() -> bool:
	game.load_room(0, 140.0)
	game.dialogue_active = true
	_tecla(KEY_P)
	expect(not get_paused() and game.sistema.pausa == null, "P durante um diálogo não pausa")
	game.dialogue_active = false
	_tecla(KEY_P)
	expect(get_paused() and game.sistema.pausa != null, "P abre a pausa")
	game.sistema.pausa.escolher(0)
	await process_frame
	expect(not get_paused() and game.sistema.pausa == null, "Continuar fecha a pausa")
	_tecla(KEY_ESCAPE)
	expect(get_paused(), "Esc também abre a pausa")
	game.sistema.pausa.escolher(2)
	expect(game.sistema.painel != null, "Opções abre o painel")
	var painel = game.sistema.painel
	painel.linha = 1
	var antes: float = float(painel.opcoes["musica"])
	painel.mudar(-1)
	expect(is_equal_approx(float(painel.opcoes["musica"]), antes - 0.1), "A diminui a música em 10%")
	painel.fechar()
	await process_frame
	expect(game.sistema.painel == null and is_equal_approx(float(Opcoes.ler(OPC)["musica"]), antes - 0.1), "fechar grava as opções")
	game.sistema.fechar_pausa()
	expect(not get_paused(), "a árvore volta a rodar")
	Opcoes.aplicar(Opcoes.PADRAO)
	return true


func get_paused() -> bool:
	return paused
