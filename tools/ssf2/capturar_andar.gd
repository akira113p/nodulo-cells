extends SceneTree
## Grava o fluxo de um andar com luta do SSF2 no jogo de verdade (scenes/main.tscn): a conversa com o chefe, a
## provocação, o corte para o Desk, a luta com o estagiário no computador, o fim, o resultado e a volta ao escritório
## com a fala 3. A luta é de verdade por --segundos-luta; depois o chefe perde as vidas que faltam (forcar_ko), para
## o vídeo não passar de um minuto. Precisa de janela (o desenho não roda em --headless):
##   godot --path . --script res://tools/ssf2/capturar_andar.gd -- --andar=seguranca --gravar=<arquivo.webm> \
##       [--segundos-luta=20] [--quadros=<pasta>]
## Com --medir=N: em tempo real, com o escritório por baixo, imprime o FPS dos N primeiros segundos de luta.

const MAIN_SCENE := preload("res://scenes/main.tscn")
const CapturarLuta := preload("res://tools/ssf2/capturar_luta.gd")
const SSF2Lutador := preload("res://scripts/ssf2/ssf2_lutador.gd")
const PASSO := 1.0 / 30.0

var _pasta := ""
var _n := 0


func _initialize() -> void:
	call_deferred("_rodar")


func _arg(nome: String, padrao: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + nome + "="):
			return a.substr(nome.length() + 3)
	return padrao


func _quadro() -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_pasta.path_join("%05d.png" % _n))
	_n += 1


func _quadros(n: int) -> void:
	for i in n:
		await _quadro()


func _tecla(k: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = true
	root.push_input(ev)
	var solta := ev.duplicate() as InputEventKey
	solta.pressed = false
	root.push_input(solta)


func _rodar() -> void:
	if _arg("medir", "") != "":
		await _medir(_arg("andar", "seguranca"), float(_arg("medir", "20")))
		quit(0)
		return
	var andar_id := _arg("andar", "seguranca")
	var arquivo := _arg("gravar", "")
	var segundos_luta := float(_arg("segundos-luta", "20"))
	_pasta = _arg("quadros", OS.get_cache_dir().path_join("ssf2_andar_quadros"))
	DirAccess.make_dir_recursive_absolute(_pasta)
	for f in DirAccess.get_files_at(_pasta):
		DirAccess.remove_absolute(_pasta.path_join(f))
	root.size = Vector2i(1280, 720)
	var game := MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	var idx := -1
	for i in game.config["salas"].size():
		if String(game.config["salas"][i].get("id", "")) == andar_id:
			idx = i
	game.load_room(idx, 400.0)
	var npc: Dictionary = {}
	for n in game.active_npcs:
		if String(n.get("id", "")).begins_with("ssf2_"):
			npc = n
	game.player.position.x = float(npc.get("x", 600.0)) - 90.0
	await _quadros(45)
	var a = game.ssf2_andar
	a.set_process(false)
	_tecla(KEY_E)  # a conversa
	while game.dialogue_active:
		await _quadros(60)
		_tecla(KEY_E)
	while a.estado in ["provocacao", "transicao"]:
		a._process(PASSO)
		await _quadro()
	var cena = a.cena
	cena.jogador_cpu = true
	cena.set_process(false)
	a.hud.set_process(false)
	var luta_t := 0.0
	var resultado_t := 0.0
	while a.estado == "luta" and resultado_t < 3.0:
		if cena.partida.fase == "luta":
			luta_t += PASSO
			if luta_t >= segundos_luta and cena.partida.lutadores[1].cs != SSF2Lutador.DEAD:
				cena.partida.forcar_ko(1)  # o resto da luta, depressa
		cena._process(PASSO)
		a.hud._process(PASSO)
		if a.hud.resultado_visivel():
			resultado_t += PASSO
		await _quadro()
	if a.estado == "luta":
		a.hud._fechar_resultado()
	await _quadros(90)  # de volta ao escritório, com a fala 3
	game.queue_free()
	var saida := []
	if arquivo != "":
		OS.execute("ffmpeg", ["-y", "-loglevel", "error", "-framerate", "30", "-i", _pasta.path_join("%05d.png")]
			+ CapturarLuta.codec_do_video(arquivo) + [arquivo], saida, true)
	print("gravado: %s (%d quadros) %s" % [arquivo, _n, "".join(saida)])
	quit(0)


func _medir(andar_id: String, segundos: float) -> void:
	root.size = Vector2i(1280, 720)
	var game := MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	for i in game.config["salas"].size():
		if String(game.config["salas"][i].get("id", "")) == andar_id:
			game.load_room(i, 400.0)
	for n in game.active_npcs:
		if String(n.get("id", "")).begins_with("ssf2_"):
			game.player.position.x = float(n.get("x", 600.0)) - 90.0
	await process_frame
	var a = game.ssf2_andar
	_tecla(KEY_E)
	while game.dialogue_active:
		await process_frame
		_tecla(KEY_E)
	while a.estado != "luta":
		await process_frame
	a.cena.jogador_cpu = true
	var tempos: Array = []
	var t0 := Time.get_ticks_usec()
	var antes := t0
	while (Time.get_ticks_usec() - t0) / 1000000.0 < segundos and a.estado == "luta":
		await process_frame
		var agora := Time.get_ticks_usec()
		tempos.append((agora - antes) / 1000.0)
		antes = agora
	tempos.sort()
	var soma := 0.0
	for t in tempos:
		soma += float(t)
	var p99: float = tempos[mini(tempos.size() - 1, int(tempos.size() * 0.99))]
	print("FPS no andar %s: media %.1f p99 %.2f ms máx %.2f ms (%d quadros)" % [andar_id, 1000.0 / (soma / tempos.size()),
		p99, float(tempos[-1]), tempos.size()])
	game.queue_free()
	await process_frame
