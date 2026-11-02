extends SceneTree

# O diretor de câmera (estado puro) e as cenas curtas no DcSubsolo: travam o jogador, Esc pula sem deixar resto.

const MAIN_SCENE := preload("res://scenes/main.tscn")
const Diretor := preload("res://scripts/subsolo/subsolo_diretor.gd")
const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")
const CENAS := ["entrada", "queda_poco", "revelacao_hub", "explosao", "porta_nucleo"]

var falhas := 0
var game: Node
var s: Node
var sub: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	_modelo()
	game = MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	s = game.sacrificio
	sub = s.subsolo
	for secao in ["_trava_e_esc", "_fim_e_pular_no_mesmo_quadro", "_de_novo", "_esc_pela_tecla", "_cenas_nos_gatilhos"]:
		var r = await call(secao)
		if r != true:
			expect(false, "seção %s não terminou (erro de script?)" % secao)
	Engine.time_scale = 1.0
	# O jogo completo mantém vários players de áudio. Encerrar o processo no
	# mesmo quadro de queue_free tornava este teste intermitente no runner:
	# o mixer ainda segurava streams e o Godot relatava recursos em uso.
	sub.parar()
	_parar_audio(game)
	game.free()
	game = null
	s = null
	sub = null
	await process_frame
	Mapa.esvaziar_cache()
	await create_timer(0.5, true, false, true).timeout
	if falhas > 0:
		push_error("SUBSOLO_DIRETOR falhou: %d" % falhas)
		quit(1)
		return
	print("SUBSOLO_DIRETOR ok")
	quit(0)


func _parar_audio(no: Node) -> void:
	for filho in no.get_children():
		_parar_audio(filho)
	if no is AudioStreamPlayer:
		(no as AudioStreamPlayer).stop()
		(no as AudioStreamPlayer).stream = null


func _modelo() -> void:
	var d = Diretor.new()
	d.carregar()
	for id in CENAS:
		var dur: float = d.duracao(id)
		expect(dur >= 5.0 and dur <= 10.0, "%s dura de 5 a 10 s (%.1f)" % [id, dur])
		var ant: Dictionary = d.amostra(id, 0.0)
		var t := 1.0 / 30.0
		while t <= dur:
			var a: Dictionary = d.amostra(id, t)
			expect((a["foco"] as Vector2).distance_to(ant["foco"]) <= 40.0, "%s: foco contínuo em t=%.2f" % [id, t])
			expect(absf(float(a["zoom"]) - float(ant["zoom"])) <= 0.03, "%s: zoom contínuo em t=%.2f" % [id, t])
			ant = a
			t += 1.0 / 30.0
		var fim: Dictionary = d.amostra(id, dur)
		expect(float(fim["letterbox"]) == 0.0 and float(fim["lenta"]) == 1.0 and float(fim["roll"]) == 0.0 and float(fim["zoom"]) == 1.0, "%s termina neutra" % id)
		expect(d.amostra(id, dur + 5.0)["foco"] == fim["foco"], "%s: depois do fim fica no fim" % id)
		expect(d.amostra(id, -3.0)["foco"] == d.amostra(id, 0.0)["foco"], "%s: antes do começo fica no começo" % id)
	var anc := Vector2(500.0, 570.0)
	expect((d.amostra("entrada", 7.0, anc)["foco"] as Vector2) == anc + Vector2(0.0, -120.0), "o foco é medido da âncora")


func _preso() -> bool:
	return game.is_player_control_frozen()


func _esperar(seg: float) -> void:
	await create_timer(seg, true, false, true).timeout


func _trava_e_esc() -> bool:
	s.phase = "subsolo"
	sub.entrar("antecamara")
	sub.tocar_cena("entrada")
	expect(sub.cena_atual() == "entrada" and sub.trava_jogador() and _preso(), "a cena trava o jogador")
	await _esperar(0.6)
	sub.pular_cena()
	expect(Engine.time_scale == 1.0, "pular devolve o tempo normal (%.2f)" % Engine.time_scale)
	expect(not _preso() and sub.cena_atual() == "", "pular destrava o jogador")
	await _esperar(1.4)
	# depois da cena de entrada vem a invasão dos universos (letterbox de 0,5 por uns 4,8 s) e só então volta a zero
	expect(sub.chuva.invadindo() and s.letterbox > 0.3, "pular a entrada dispara a invasão, com letterbox (%.2f)" % s.letterbox)
	sub.chuva._invasao_t = 99.0
	sub.chuva.avancar(0.1, game.player.position)
	await _esperar(1.4)
	expect(s.letterbox < 0.1, "o letterbox volta a zero (%.2f)" % s.letterbox)
	expect(is_equal_approx(s.roll_extra, 0.0), "a inclinação da cena some")
	return true


func _fim_e_pular_no_mesmo_quadro() -> bool:
	var fins := []
	var cb := func(id): fins.append(id)
	sub.cena_fim.connect(cb)
	sub.tocar_cena("queda_poco")
	sub._t_cena = sub._diretor.duracao("queda_poco") - 0.001
	sub._process(0.01)
	sub.pular_cena()
	expect(fins == ["queda_poco"], "a cena acaba uma vez só (%s)" % str(fins))
	sub.cena_fim.disconnect(cb)
	return true


func _de_novo() -> bool:
	sub.tocar_cena("queda_poco")
	expect(sub.cena_atual() == "queda_poco", "tocar a mesma cena de novo funciona")
	sub.tocar_cena("explosao")
	expect(sub.cena_atual() == "queda_poco", "uma cena em curso não é trocada")
	sub.pular_cena()
	return true


func _esc_pela_tecla() -> bool:
	sub.tocar_cena("revelacao_hub")
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	sub._input(e)
	expect(sub.cena_atual() == "" and Engine.time_scale == 1.0, "Esc pula a cena")
	return true


func _cenas_nos_gatilhos() -> bool:
	s.phase = "subsolo"
	sub.entrar("poco_a")
	expect(sub.cena_atual() == "queda_poco", "entrar no poço A toca a queda")
	sub.pular_cena()
	sub.entrar("hub")
	expect(sub.cena_atual() == "revelacao_hub", "entrar no hub toca a revelação")
	sub.pular_cena()
	sub.entrar("poco_a")
	sub.pular_cena()
	sub.entrar("hub")
	expect(sub.cena_atual() == "", "a revelação do hub toca uma vez só por Subsolo")
	sub.fuga_iniciada.emit()
	expect(sub.cena_atual() == "explosao", "a sobrecarga toca a explosão")
	sub.pular_cena()
	sub.entrar("final")
	expect(sub.cena_atual() == "porta_nucleo", "chegar ao corredor final toca a porta do Núcleo")
	sub.pular_cena()
	return true


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
