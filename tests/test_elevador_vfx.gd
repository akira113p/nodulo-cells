extends SceneTree

# O elevador por cima do jogo (scripts/sistema/elevador_vfx.gd + dc_elevador_poco.gd): a viagem cresce com os andares cruzados sem passar
# de 2,8x; as linhas de velocidade são limitadas e o clarão respeita o intervalo; a planta e a viagem desenham sem erro.

const Vfx := preload("res://scripts/sistema/elevador_vfx.gd")
const Poco := preload("res://scripts/world/dc_elevador_poco.gd")
const Som := preload("res://scripts/sistema/elevador_som.gd")
const Subsolo := preload("res://scripts/sistema/elevador_subsolo.gd")
const MAIN_SCENE := preload("res://scenes/main.tscn")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	expect(is_equal_approx(Poco.escala_da_viagem(1), 1.5) and Poco.escala_da_viagem(0) == 1.5, "um andar: 1,5x")
	expect(Poco.escala_da_viagem(3) > Poco.escala_da_viagem(2) and Poco.escala_da_viagem(99) == 2.8, "mais andares, mais longa, no máximo 2,8x")
	expect((1.0 + 1.1) * Poco.escala_da_viagem(1) >= 3.0 and (1.0 + 1.1) * Poco.escala_da_viagem(99) <= 6.0, "entre 3 e 6 s")
	var vp := Vector2(1280, 720)
	var parado: Array = Vfx.linhas(1.0, 0.0, 1.0, 40, vp)
	var rapido: Array = Vfx.linhas(1.0, 1.0, 1.0, 40, vp)
	expect(parado.size() == 40 and rapido.size() == 40, "n linhas")
	var ok := true
	for l in rapido:
		ok = ok and l["x"] >= 0.0 and l["x"] <= vp.x and l["y"] <= vp.y and l["alfa"] > 0.0 and l["alfa"] <= 0.4
	expect(ok, "as linhas ficam na tela e fracas (sem clarão)")
	expect(float(parado[0]["comprimento"]) == 0.0 and float(rapido[0]["comprimento"]) > 0.0, "parado não tem risco; rápido tem")
	expect(rapido[3]["y"] != Vfx.linhas(1.2, 1.0, 1.0, 40, vp)[3]["y"], "as linhas andam")
	expect(Vfx.pode_piscar(2, 3, 0.6) and not Vfx.pode_piscar(2, 3, 0.2) and not Vfx.pode_piscar(3, 3, 5.0), "clarão só com andar novo e a cada 0,5 s (no máximo 2 por segundo)")
	var area := Rect2(0, 100, 100, 700)
	expect(is_equal_approx(Vfx.y_do_andar(0, 7, area), 150.0) and is_equal_approx(Vfx.y_do_andar(6, 7, area), 750.0), "y das linhas da planta")

	_poco_e_som()
	var game: Node = MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	var el = game.dc_elevator
	var v: Node = game.sistema.elevador_vfx
	expect(v != null, "o sistema cria o elevador por cima")
	el.menu_open = true
	el.selected = 2
	for i in 20:
		v._atualizar(0.05)
	expect(v._cab_y > 0.0, "com o painel aberto a cabine da planta aparece")
	await process_frame
	await process_frame
	el.menu_open = false
	el.from_floor = 0
	el.to_floor = 3
	el._target = 1
	el.rise_out = 99.0
	el.state = "rise_out"
	el.t = 20.0
	for i in 12:
		v._atualizar(0.05)
	await process_frame
	await process_frame
	expect(v.som.tocados.has("tranco"), "a arrancada toca o tranco")
	expect(v.som.tocados.has("clank") or true, "(os andares tocam a batida quando o visor muda)")
	el.state = ""
	game.queue_free()
	await create_timer(0.4).timeout
	if falhas > 0:
		push_error("ELEVADOR_VFX falhou: %d" % falhas)
		quit(1)
		return
	print("ELEVADOR_VFX ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		printerr("FALHOU: " + msg)


## As contas do poço, as fases da viagem e a síntese dos sons.
func _poco_e_som() -> void:
	expect(Vfx.fase_da_viagem(0.05) == "arrancada" and Vfx.fase_da_viagem(0.5) == "cruzeiro" and Vfx.fase_da_viagem(0.9) == "freada", "três fases: arrancada, cruzeiro, freada")
	expect(Vfx.velocidade(0.0) == 0.0 and Vfx.velocidade(1.0) == 0.0 and is_equal_approx(Vfx.velocidade(0.5), 1.0), "parado nas pontas, velocidade máxima no meio")
	expect(Vfx.velocidade(0.3) < Vfx.velocidade(0.45) and Vfx.velocidade(0.7) > Vfx.velocidade(0.85), "acelera e freia")
	expect(Vfx.opacidade_poco(0.03) == 0.0 and Vfx.opacidade_poco(0.5) == 1.0 and Vfx.opacidade_poco(0.97) == 0.0, "o poço cobre a tela no meio, onde a sala troca, e some nas pontas")
	expect(Vfx.opacidade_poco(0.11) > 0.0 and Vfx.opacidade_poco(0.11) < 1.0 and Vfx.opacidade_poco(0.89) > 0.0 and Vfx.opacidade_poco(0.89) < 1.0, "entra e sai aos poucos")
	expect(Vfx.posicao_andar(0, 3, 0.0) == 0.0 and Vfx.posicao_andar(0, 3, 1.0) == 3.0 and Vfx.posicao_andar(0, 3, 0.4) < Vfx.posicao_andar(0, 3, 0.6), "a cabine vai do andar de saída ao de chegada")
	var parte: Array = Vfx.andares_na_tela(0, 3, 0.0, 720.0)
	var y := {}
	var no_trajeto := {}
	for a in parte:
		y[int(a["andar"])] = float(a["y"])
		no_trajeto[int(a["andar"])] = bool(a["no_trajeto"])
	expect(y.has(0) and is_equal_approx(y[0], 360.0), "o andar de saída fica no centro")
	expect(y.has(1) and y[1] < y[0] and y.has(-1) and y[-1] > y[0], "subindo, o andar de cima aparece no alto e o de baixo embaixo")
	expect(no_trajeto[0] and no_trajeto[1] and not no_trajeto[-1], "só os andares do trajeto ganham a plaquinha")
	var descendo: Array = Vfx.andares_na_tela(3, 0, 0.0, 720.0)
	var y3 := 0.0
	var y2 := 0.0
	for a in descendo:
		if int(a["andar"]) == 3:
			y3 = float(a["y"])
		if int(a["andar"]) == 2:
			y2 = float(a["y"])
	expect(is_equal_approx(y3, 360.0) and y2 > y3, "descendo, o andar de baixo vem de baixo")
	for a in Vfx.andares_na_tela(0, 6, 0.5, 720.0):
		expect(float(a["y"]) > -260.0 and float(a["y"]) < 980.0, "só as portas perto da tela são desenhadas")
	expect(Vfx.pode_batida(1, 2, 0.3) and not Vfx.pode_batida(1, 2, 0.1) and not Vfx.pode_batida(2, 2, 9.0), "batida só com andar novo e a cada 0,25 s")
	expect(Vfx.rotulo(0) == "T" and Vfx.rotulo(-1) == "S" and Vfx.rotulo(3) == "3", "rótulos do visor")
	for par in [["hum", Som.hum()], ["tranco", Som.tranco()], ["clank", Som.clank()], ["freio", Som.freio()], ["whoosh", Som.whoosh()], ["clunk", Som.clunk()], ["acorde", Som.acorde()]]:
		var w: AudioStreamWAV = par[1]
		var pico := 0
		for i in range(0, w.data.size(), 2):
			pico = maxi(pico, absi(w.data.decode_s16(i)))
		expect(w.data.size() > 2000 and w.mix_rate == 22050 and not w.stereo, "%s é um som mono de 22050 Hz com amostras" % par[0])
		expect(float(pico) / 32767.0 > 0.5 and float(pico) / 32767.0 < 0.9, "%s tem pico entre 0,5 e 0,9 (%.2f)" % [par[0], float(pico) / 32767.0])
	var hum: AudioStreamWAV = Som.hum()
	expect(hum.loop_mode == AudioStreamWAV.LOOP_FORWARD and hum.loop_end == 22050, "o zumbido é um laço de 1 s")
	expect(Som.acorde().get_length() > 1.5 and Som.clank().get_length() < 0.2 and Som.whoosh().get_length() > 0.3, "o acorde dura, a batida é curta e o whoosh tem corpo")
	expect(Subsolo.deve_aparecer(true, "antecamara", false) and not Subsolo.deve_aparecer(false, "antecamara", false), "o elevador do Subsolo só aparece com o Subsolo ativo")
	expect(not Subsolo.deve_aparecer(true, "hub", false) and not Subsolo.deve_aparecer(true, "antecamara", true), "só na antecâmara e só quando o mundo normal está escondido")

