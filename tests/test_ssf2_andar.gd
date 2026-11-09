extends SceneTree

# As lutas do SSF2 nos andares 3 e 4 ligadas ao onboarding (scripts/ssf2/ssf2_andar.gd e os ganchos do game.gd):
# as falas 1–2 do chefe, a luta no lugar da missão, a vitória conclui a missão e mostra a fala 3, a derrota mostra o
# cartão da lição e "Tentar de novo" baixa o nível do computador, "Sair da luta" volta sem concluir, o andar já
# vencido só tem a fala 3 e as teclas do escritório não vazam durante a luta.

const MAIN_SCENE := preload("res://scenes/main.tscn")
const SSF2Dados := preload("res://scripts/ssf2/ssf2_dados.gd")

var falhas := 0
var game: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	game = MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	var tem := game.get("ssf2_andar") != null
	expect(tem, "o jogo tem o nó das lutas do SSF2")
	if tem:
		for secao in ["_andar3_fluxo", "_andar4_fluxo", "_derrota_cartao", "_tentar_de_novo_cinco_vezes", "_sair_da_luta",
				"_ja_vencido", "_teclas_nao_vazam", "_demonstracao_do_andar3", "_demo_esc_e_retentativa", "_crise_com_provocacao"]:
			var r = await call(secao)
			if r != true:
				expect(false, "seção %s não terminou (erro de script?)" % secao)
	game.queue_free()
	await process_frame
	if falhas > 0:
		push_error("SSF2_ANDAR falhou: %d" % falhas)
		quit(1)
		return
	print("SSF2_ANDAR ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)


# --- ajuda ----------------------------------------------------------------------------------------------

func _sala(id: String) -> int:
	for i in game.config["salas"].size():
		if String(game.config["salas"][i].get("id", "")) == id:
			return i
	return -1


func _andar(id: String) -> Dictionary:
	game.dialogue_active = false
	game.completed_missions.erase("seguranca_aprovada")
	game.completed_missions.erase("crise_resolvida")
	# o desafio do andar (triagem, quadro de riscos) tem o próprio teste; aqui ele já foi feito
	if game.get("andares") != null:
		game.andares.feitos[id] = {"bonus": 0, "acertos": 0, "total": 6, "andar": id}
	game.load_room(_sala(id), 400.0)
	for npc in game.active_npcs:
		if String(npc.get("id", "")).begins_with("ssf2_"):
			return npc
	return {}


func _tecla(k: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = true
	root.push_input(ev)
	var solta := ev.duplicate() as InputEventKey
	solta.pressed = false
	root.push_input(solta)


## Fala com o chefe ([E] perto dele) e devolve as falas mostradas.
func _falar(npc: Dictionary) -> Array:
	game.player.position.x = float(npc.get("x", 0.0)) - 60.0
	_tecla(KEY_E)
	return (game.dialogue_lines as Array).duplicate() if game.dialogue_active else []


## Fala com o chefe e passa as falas até a luta começar.
func _ate_a_luta(npc: Dictionary) -> bool:
	_falar(npc)
	var a = game.ssf2_andar
	for i in 10:
		if not game.dialogue_active:
			break
		_tecla(KEY_E)
	for i in 400:
		if a.estado == "luta":
			break
		a._process(1.0 / 30.0)
	if a.estado != "luta" or a.cena == null:
		return false
	if a.cena.modo == "demo":  # o andar 3 começa pela demonstração; estas seções querem a luta
		a.cena.pular_demo()
	a.cena.partida.fase = "luta"
	return true


func _passos(n: int) -> void:
	var c = game.ssf2_andar.cena
	for i in n:
		if c == null or c.partida.fase == "fim":
			return
		c._passo()


## O lutador i perde as duas vidas e a partida vai até o fim; o resultado é confirmado.
func _derrota_de(i: int) -> void:
	var a = game.ssf2_andar
	for k in 2:
		a.cena.partida.forcar_ko(i)
		_passos(45)
	_passos(300)
	a.hud._fechar_resultado()


func _contar(no: Node, classe: String) -> int:
	var n := 1 if no.is_class(classe) else 0
	for f in no.get_children():
		n += _contar(f, classe)
	return n


# --- seções ---------------------------------------------------------------------------------------------

func _andar3_fluxo() -> bool:
	return await _fluxo("seguranca", "seguranca_aprovada")


func _andar4_fluxo() -> bool:
	return await _fluxo("crise", "crise_resolvida")


func _fluxo(id: String, missao: String) -> bool:
	var npc := _andar(id)
	expect(not npc.is_empty(), "%s: o chefe está no andar" % id)
	var falas: Array = npc.get("dialogos", [])
	var vistas := _falar(npc)
	expect(vistas == [falas[0], falas[1]], "%s: antes da luta, as falas 1 e 2 (%s)" % [id, str(vistas)])
	game.dialogue_active = false
	var a = game.ssf2_andar
	expect(await _ate_a_luta(npc), "%s: no fim das falas começa a luta (estado %s)" % [id, a.estado])
	expect(not game.completed_missions.has(missao), "%s: a missão não conclui só com a conversa" % id)
	expect(game.is_player_control_frozen(), "%s: o estagiário do escritório fica parado durante a luta" % id)
	_derrota_de(1)
	await process_frame
	expect(bool(game.completed_missions.get(missao, false)), "%s: vitória conclui a missão" % id)
	expect(game.dialogue_active and game.dialogue_lines == [falas[2]], "%s: depois da vitória, a fala 3 (%s)" % [id, str(game.dialogue_lines)])
	expect(a.cena == null and a.hud == null and a.get_child_count() == 0, "%s: a luta foi liberada (%d nós)" % [id, a.get_child_count()])
	expect(a.estado == "fora", "%s: de volta ao andar (estado %s)" % [id, a.estado])
	game.dialogue_active = false
	return true


func _derrota_cartao() -> bool:
	var npc := _andar("seguranca")
	game.dialogue_active = false
	var a = game.ssf2_andar
	expect(await _ate_a_luta(npc), "a luta começa")
	# o Drill Rush (no chão e no ar) acertou mais que o Mach Tornado
	a.cena.partida.acertos[0] = {"b": 2, "b_forward": 1, "b_forward_air": 2}
	_derrota_de(0)
	await process_frame
	var lutas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ssf2_lutas.json"))
	expect(a.estado == "cartao", "derrota: cartão (estado %s)" % a.estado)
	expect(a.hud != null and a.hud.cartao_visivel(), "o cartão aparece")
	expect(a.hud != null and a.hud.cartao_texto() == String(lutas["seguranca"]["licoes"]["b_forward"]["cartao"]),
		"a lição do Drill Rush (\"%s\")" % (a.hud.cartao_texto() if a.hud != null else ""))
	expect(not game.completed_missions.has("seguranca_aprovada"), "derrota não conclui a missão")
	a.hud.botao("Sair da luta").pressed.emit()
	await process_frame
	return true


func _tentar_de_novo_cinco_vezes() -> bool:
	var npc := _andar("seguranca")
	game.dialogue_active = false
	var a = game.ssf2_andar
	a.nivel_atual["seguranca"] = 5
	await process_frame
	var tocadores := _contar(root, "AudioStreamPlayer")
	var bus := AudioServer.get_bus_index("Master")
	var volume := AudioServer.get_bus_volume_db(bus)
	var mudo := AudioServer.is_bus_mute(bus)
	expect(await _ate_a_luta(npc), "a luta começa")
	var niveis := []
	for k in 5:
		_derrota_de(0)
		await process_frame
		expect(a.estado == "cartao", "derrota %d: cartão (estado %s)" % [k + 1, a.estado])
		a.hud.botao("Tentar de novo").pressed.emit()
		await process_frame
		niveis.append(int(a.nivel_atual["seguranca"]))
		expect(a.estado == "luta" and a.cena != null, "tentar de novo %d: partida nova" % (k + 1))
		if a.cena != null:
			a.cena.partida.fase = "luta"
		expect(a.get_child_count() == 2, "tentar de novo %d: só a cena e o placar da luta atual (%d nós)" % [k + 1, a.get_child_count()])
	expect(niveis == [4, 3, 2, 1, 1], "o nível cai um por derrota, até 1 (%s)" % str(niveis))
	a.cena.pausar(true)
	a.hud.botao("Sair da luta").pressed.emit()
	await process_frame
	await process_frame
	expect(_contar(root, "AudioStreamPlayer") == tocadores, "nenhum AudioStreamPlayer sobrando (%d → %d)" % [tocadores, _contar(root, "AudioStreamPlayer")])
	expect(Engine.time_scale == 1.0, "Engine.time_scale volta a 1")
	expect(AudioServer.get_bus_volume_db(bus) == volume and AudioServer.is_bus_mute(bus) == mudo, "o Master volta como estava")
	return true


func _sair_da_luta() -> bool:
	var npc := _andar("seguranca")
	game.dialogue_active = false
	var a = game.ssf2_andar
	expect(await _ate_a_luta(npc), "a luta começa")
	_tecla(KEY_ESCAPE)
	expect(a.cena.pausada and a.hud.pausa_visivel(), "Esc pausa a luta")
	a.hud.botao("Sair da luta").pressed.emit()
	await process_frame
	expect(a.estado == "fora" and a.cena == null, "Sair da luta volta ao andar (estado %s)" % a.estado)
	expect(game.current_room_idx == _sala("seguranca"), "continua no 3º andar")
	expect(not game.completed_missions.has("seguranca_aprovada"), "sair não conclui a missão")
	expect(not game.is_player_control_frozen(), "o estagiário anda de novo")
	expect(npc in game.active_npcs or _tem_npc(String(npc.get("id", ""))), "o Meta Knight volta para o andar")
	return true


func _tem_npc(id: String) -> bool:
	for n in game.active_npcs:
		if String(n.get("id", "")) == id:
			return true
	return false


func _ja_vencido() -> bool:
	var npc := _andar("seguranca")
	game.completed_missions["seguranca_aprovada"] = true
	var falas: Array = npc.get("dialogos", [])
	var vistas := _falar(npc)
	expect(vistas == [falas[2]], "andar já vencido: só a fala 3 (%s)" % str(vistas))
	_tecla(KEY_E)
	expect(not game.dialogue_active, "a fala acaba")
	expect(game.ssf2_andar.estado == "fora" and game.ssf2_andar.cena == null, "sem luta")
	game.completed_missions.erase("seguranca_aprovada")
	return true


func _teclas_nao_vazam() -> bool:
	var npc := _andar("seguranca")
	game.dialogue_active = false
	var a = game.ssf2_andar
	expect(await _ate_a_luta(npc), "a luta começa")
	var skin := String(game.player.current_skin)
	var sala: int = game.current_room_idx
	var glitches := _contar_glitches(root)
	for k in [KEY_E, KEY_T, KEY_B, KEY_J, KEY_L, KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F7, KEY_F8, KEY_F9,
			KEY_F10, KEY_F11, KEY_F12]:
		_tecla(k)
	await process_frame
	expect(String(game.player.current_skin) == skin, "a skin não muda (%s)" % String(game.player.current_skin))
	expect(not game.dialogue_active, "nenhum diálogo abre")
	expect(not game.battle_mgr.is_active, "nenhuma batalha Pokémon")
	expect(not game.admin_menu.is_open(), "o menu admin não abre")
	expect(not game.sacrificio.active(), "o alarme não dispara")
	expect(not game.gta_cameo.is_running(), "o CJ não aparece")
	expect(_contar_glitches(root) == glitches, "nenhum glitch")
	expect(game.current_room_idx == sala, "continua no andar")
	expect(Engine.time_scale == 1.0, "a velocidade não muda")
	expect(a.estado == "luta", "a luta continua (estado %s)" % a.estado)
	a.cena.pausar(true)
	a.hud.botao("Sair da luta").pressed.emit()
	await process_frame
	return true


func _contar_glitches(no: Node) -> int:
	var n := 0
	var s = no.get_script()
	if s != null and String(s.resource_path).contains("/glitch/"):
		n += 1
	for f in no.get_children():
		n += _contar_glitches(f)
	return n


# --- demonstração do andar 3 e o palco do andar 4 ---------------------------------------------------------

func _demonstracao_do_andar3() -> bool:
	var npc := _andar("seguranca")
	var a = game.ssf2_andar
	var lutas: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ssf2_lutas.json"))
	var demo: Array = lutas["seguranca"]["demonstracao"]
	# a triagem vem antes: sem o desafio feito ela abre e nada de demonstração ainda
	game.andares.feitos.erase("seguranca")
	_falar(npc)
	for i in 10:
		if not game.dialogue_active:
			break
		_tecla(KEY_E)
	expect(game.andares.estado != "fora" and a.estado == "fora", "a triagem abre antes da demonstração (andares %s, SSF2 %s)" % [game.andares.estado, a.estado])
	game.andares.encerrar()
	a._apos_o_desafio({"bonus": 0})
	expect(a.estado == "transicao", "sem provocação: o corte vai direto (estado %s)" % a.estado)
	for i in 400:
		if a.estado == "luta":
			break
		a._process(1.0 / 30.0)
	expect(a.estado == "luta" and a.cena != null and a.cena.modo == "demo", "depois do corte começa a demonstração (estado %s)" % a.estado)
	if a.cena == null:
		return true
	expect(a.cena.partida.palco == SSF2Dados.palco_por_nome("janelas"), "o palco é o das janelas")
	expect(a.hud.fala_visivel() == String(demo[0]["fala"]), "a primeira fala aparece (\"%s\")" % a.hud.fala_visivel())
	expect(a.cena.partida.fase == "pronto" and a.cena.partida.tick == 0, "a partida não anda na demonstração")
	for k in 40:
		a.cena._passo()
	expect(a.cena.partida.tick == 0, "a lógica da luta não corre na demonstração")
	_tecla(KEY_J)
	expect(a.hud.fala_visivel() == String(demo[1]["fala"]), "J avança para a segunda fala")
	_tecla(KEY_ENTER)
	_tecla(KEY_SPACE)
	_tecla(KEY_J)
	_tecla(KEY_ENTER)
	expect(a.cena.modo == "demo" and a.hud.fala_visivel() == String(demo[5]["fala"]), "a sexta fala (modo %s)" % a.cena.modo)
	for k in 200:
		a.cena._passo()  # as ações rodam: popup, infecção, quedas, vírus
	_tecla(KEY_J)
	expect(a.cena.modo == "luta", "depois da última fala começa a luta (modo %s)" % a.cena.modo)
	expect(a.hud.botao("Continuar") != null, "o placar da luta foi montado")
	expect(a.cena.partida.fase == "pronto", "a luta começa no 3-2-1")
	expect(a.cena.partida.perigos != null, "os apps caindo estão ligados")
	_derrota_de_sem_cartao()
	return true


func _derrota_de_sem_cartao() -> void:
	var a = game.ssf2_andar
	a.cena.partida.fase = "luta"
	a.cena.pausar(true)
	a.hud.botao("Sair da luta").pressed.emit()


func _demo_esc_e_retentativa() -> bool:
	var npc := _andar("seguranca")
	var a = game.ssf2_andar
	_falar(npc)
	for i in 10:
		if not game.dialogue_active:
			break
		_tecla(KEY_E)
	for i in 400:
		if a.estado == "luta":
			break
		a._process(1.0 / 30.0)
	expect(a.cena != null and a.cena.modo == "demo", "a demonstração começa")
	_tecla(KEY_ESCAPE)
	expect(a.cena.modo == "luta" and not a.cena.pausada, "Esc pula a demonstração inteira (modo %s)" % a.cena.modo)
	a.cena.partida.fase = "luta"
	_derrota_de(0)
	await process_frame
	a.hud.botao("Tentar de novo").pressed.emit()
	await process_frame
	expect(a.estado == "luta" and a.cena != null and a.cena.modo == "luta", "Tentar de novo não repete a demonstração")
	a.cena.pausar(true)
	a.hud.botao("Sair da luta").pressed.emit()
	await process_frame
	return true


func _crise_com_provocacao() -> bool:
	var npc := _andar("crise")
	var a = game.ssf2_andar
	_falar(npc)
	for i in 10:
		if not game.dialogue_active:
			break
		_tecla(KEY_E)
	expect(a.estado == "provocacao", "a crise segue com a provocação (estado %s)" % a.estado)
	for i in 600:
		if a.estado == "luta":
			break
		a._process(1.0 / 30.0)
	expect(a.estado == "luta" and a.cena != null and a.cena.modo == "luta", "e depois vai direto para a luta")
	expect(a.cena.partida.palco == SSF2Dados.palco_por_nome("desk"), "no palco desk (com a mesa)")
	expect(a.cena.partida.perigos == null, "sem apps caindo")
	a.cena.pausar(true)
	a.hud.botao("Sair da luta").pressed.emit()
	await process_frame
	return true
