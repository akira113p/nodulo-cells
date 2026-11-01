extends SceneTree

# O mundo vivo dos andares 0–2 (andares_props.gd, andares_arcade.gd, props_logica.gd, arcade_logica.gd): o adereço mais perto, o fliperama
# jogável de 25 s, as páginas de lore, o recorde da Célula, os balões dos colegas e o progresso salvo (num arquivo de teste).

const Props := preload("res://scripts/andares/props_logica.gd")
const Arcade := preload("res://scripts/andares/arcade_logica.gd")
const MAIN_SCENE := preload("res://scenes/main.tscn")
const TESTE := "user://progresso_teste.cfg"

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
	game.andares.props.caminho_progresso = TESTE
	game.andares.props.progresso = {"recorde_celula": 0.0, "paginas": [], "recorde_arcade": 0}
	for secao in ["_impressora_e_bebedouro", "_segredos", "_fliperama", "_recorde_da_celula", "_baloes"]:
		var r = await call(secao)
		if r != true:
			expect(false, "seção %s não terminou (erro de script?)" % secao)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TESTE))
	game.queue_free()
	await process_frame
	if falhas > 0:
		push_error("ANDARES_PROPS falhou: %d" % falhas)
		quit(1)
		return
	print("ANDARES_PROPS ok")
	quit(0)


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


func _ir(sala: String, x: float) -> void:
	game.dialogue_active = false
	game.load_room(_sala(sala), x)
	game.player.position.x = x


# --- regras puras ---------------------------------------------------------------------------------------

func _puro() -> void:
	var d: Dictionary = Props.carregar()
	var lista: Array = d["interativos"]
	expect(Props.proximo("saguao", 600.0, lista).get("tipo") == "bebedouro", "perto do bebedouro, o bebedouro")
	expect(Props.proximo("saguao", 500.0, lista).get("tipo") == "segredo", "perto da planta, o segredo")
	expect(Props.proximo("saguao", 300.0, lista).is_empty(), "longe de tudo, nada")
	expect(Props.proximo("salao", 600.0, lista).is_empty(), "o bebedouro da recepção não aparece no Open Space")
	expect(Props.proximo("laboratorio", 1030.0, lista).get("tipo") == "fliperama", "o do meio é o jogável")
	expect(Props.formatar_tempo(18.44) == "18,4 s", "tempo com vírgula")
	expect(Props.novo_recorde(0.0, 20.0) and Props.novo_recorde(20.0, 18.0) and not Props.novo_recorde(18.0, 19.0) and not Props.novo_recorde(0.0, 0.0), "regra do recorde")
	var r1: Dictionary = Props.registrar_pagina([], 1)
	var r2: Dictionary = Props.registrar_pagina(r1["salvas"], 1)
	expect(bool(r1["nova"]) and not bool(r2["nova"]) and int(r2["total"]) == 1, "página lida duas vezes conta uma")
	expect((d["paginas"] as Array).size() == 3 and (d["dicas_impressora"] as Array).size() >= 5, "dados das páginas e das dicas")
	# progresso salvo e lido
	var caminho := "user://progresso_unidade.cfg"
	expect(Props.gravar_progresso({"recorde_celula": 17.5, "paginas": [0, 2], "recorde_arcade": 130}, caminho), "grava o progresso")
	var lido: Dictionary = Props.ler_progresso(caminho)
	expect(is_equal_approx(float(lido["recorde_celula"]), 17.5) and lido["paginas"] == [0, 2] and int(lido["recorde_arcade"]) == 130, "lê o que gravou")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(caminho))
	expect(int(Props.ler_progresso("user://nao_existe.cfg")["recorde_arcade"]) == 0, "sem arquivo, progresso zerado")
	# o fliperama
	var e: Dictionary = Arcade.novo(5)
	e["itens"].append({"nome": "maximumtomato", "bom": true, "x": e["x"], "y": Arcade.ALTURA - 40.0, "v": 0.0})
	var ev: Array = Arcade.passo(e, 0.016, 0.0)
	expect(ev.size() >= 1 and ev[0]["tipo"] == "bom" and int(e["pontos"]) == 10 and int(e["combo"]) == 1, "pegar um item bom dá 10 pontos")
	e["itens"].append({"nome": "explodingtag", "bom": false, "x": e["x"], "y": Arcade.ALTURA - 40.0, "v": 0.0})
	Arcade.passo(e, 0.016, 0.0)
	expect(int(e["pontos"]) == 0 and int(e["combo"]) == 0 and int(e["batidas"]) == 1, "o item mau tira 15 (sem ficar negativo) e zera o combo")
	var a: Dictionary = Arcade.novo(99)
	var b: Dictionary = Arcade.novo(99)
	for k in 700:
		var dir := 1.0 if (k / 60) % 2 == 0 else -1.0
		Arcade.passo(a, 0.04, dir)
		Arcade.passo(b, 0.04, dir)
	expect(Arcade.fim(a) and int(a["pontos"]) == int(b["pontos"]), "a mesma semente dá o mesmo resultado e o jogo acaba em 25 s")
	expect(Arcade.passo(a, 0.1, 0.0).is_empty(), "depois do fim nada acontece")
	expect(Arcade.nota(0) != Arcade.nota(250), "a nota muda com os pontos")
	var parado: Dictionary = Arcade.novo(3)
	for k in 700:
		Arcade.passo(parado, 0.04, 0.0)
	expect(int(parado["pontos"]) >= 0, "a pontuação nunca fica negativa")


# --- no jogo --------------------------------------------------------------------------------------------

func _impressora_e_bebedouro() -> bool:
	_ir("salao", 1630.0)
	_tecla(KEY_E)
	expect(game.toast_text.contains("impressora") and game.toast_timer > 0.0, "a impressora cospe uma dica (%s)" % game.toast_text.left(40))
	var primeira: String = game.toast_text
	_tecla(KEY_E)
	expect(game.toast_text != primeira, "a próxima dica é outra")
	_ir("saguao", 600.0)
	_tecla(KEY_E)
	expect(game.toast_text.contains("Bebedouro"), "o bebedouro responde")
	return true


func _segredos() -> bool:
	_ir("saguao", 445.0)
	_tecla(KEY_E)
	expect(game.toast_text.contains("Página 1/3") and game.toast_text.contains("nova"), "o primeiro segredo é uma página nova")
	_tecla(KEY_E)
	expect(game.toast_text.contains("Página 1/3") and not game.toast_text.contains("nova"), "ler de novo não conta outra vez")
	expect(0 in game.andares.props.progresso["paginas"], "a página fica no progresso")
	expect(0 in Props.ler_progresso(TESTE)["paginas"], "e no arquivo salvo")
	return true


func _fliperama() -> bool:
	_ir("laboratorio", 1030.0)
	_tecla(KEY_E)
	expect(game.andares.estado == "arcade" and game.andares.tela != null, "o fliperama abre o jogo")
	expect(game.is_player_control_frozen(), "o estagiário fica parado enquanto joga")
	for k in [KEY_B, KEY_L, KEY_J]:
		_tecla(k)
	expect(not game.sacrificio.active() and game.andares.estado == "arcade", "B e L não vazam")
	var tela = game.andares.tela
	for k in 700:
		tela._atualizar(0.04)
	expect(tela.fase == "fim", "25 s depois o jogo acaba")
	var pontos: int = int(tela.e["pontos"])
	tela.concluir()
	await process_frame
	expect(game.andares.estado == "fora" and game.andares.tela == null, "a tela some")
	expect(int(game.andares.props.progresso["recorde_arcade"]) == pontos, "o recorde de pontos fica salvo (%d)" % pontos)
	_tecla(KEY_E)
	_tecla(KEY_ESCAPE)
	await process_frame
	game.andares.encerrar()
	return true


func _recorde_da_celula() -> bool:
	game.completed_missions.erase("celula_dourada")
	_ir("laboratorio", 300.0)
	var props = game.andares.props
	game.player.position.x = 520.0
	props._process(0.5)
	expect(props._lab_ativo, "o cronômetro começa quando o estagiário sai do elevador")
	for k in 40:
		props._process(0.5)
	game.completed_missions["celula_dourada"] = true
	props._process(0.1)
	expect(game.toast_text.contains("Célula Dourada em") and game.toast_text.contains("recorde"), "ao pegar a Célula mostra o tempo (%s)" % game.toast_text.left(60))
	expect(float(props.progresso["recorde_celula"]) > 20.0, "o recorde fica salvo")
	game.completed_missions.erase("celula_dourada")
	return true


func _baloes() -> bool:
	_ir("saguao", 700.0)
	var props = game.andares.props
	var perto := -1.0
	for npc in game.active_npcs:
		if String(npc.get("sprite", "")) == "npc_banker":
			perto = float(npc["x"])
	game.player.position.x = perto
	game.player.is_rolling = true
	props._process(0.1)
	expect(props._bolhas.size() >= 1, "rolar perto de um colega faz ele reclamar")
	game.player.is_rolling = false
	return true
