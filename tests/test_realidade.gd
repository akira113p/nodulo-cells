extends SceneTree

# A instabilidade da realidade (scripts/glitch/realidade_campo.gd + realidade.gd + o gancho no dc_world): a frente alcança os objetos na ordem
# da direção de arte (mesa, personagens, parede, chão, exterior), a intensidade sobe e some no fim, os operadores são determinísticos, em
# pixels inteiros e dentro dos limites, "Reduzir efeitos" corta a inversão, as cópias ficam só em ciano e magenta, poucos pixels para os lados, e depois do evento nada fica alterado.

const Campo := preload("res://scripts/glitch/realidade_campo.gd")
const MAIN_SCENE := preload("res://scenes/main.tscn")

var falhas := 0
var cfg: Dictionary = {}
var _tratou := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	cfg = Campo.carregar()
	expect(cfg.has("presets") and cfg["presets"].has("rachadura") and cfg["presets"].has("duas_realidades") and cfg["presets"].has("varredura"), "os três presets existem")
	expect(Campo.categoria("wall") == "parede" and Campo.categoria("backdrop") == "exterior" and Campo.categoria("actors") == "ator" and Campo.categoria("props") == "prop" and Campo.categoria("qualquer") == "prop", "categorias pela camada")
	var ev := Campo.novo(cfg, "rachadura", Vector2(500, 400), 1.0, 7, 0.0)
	expect(not ev.is_empty() and Campo.novo(cfg, "nao_existe", Vector2.ZERO, 1.0, 1, 0.0).is_empty(), "evento novo, e preset desconhecido não cria nada")
	# ordem da propagação: a mesma distância, categorias diferentes
	var c := Vector2(500, 400)
	var ordem := []
	for cat in ["prop", "ator", "parede", "chao", "frente", "exterior"]:
		ordem.append(Campo.chegada(ev, cfg, c, cat))
	var cresce := true
	for i in range(1, ordem.size()):
		cresce = cresce and float(ordem[i]) >= float(ordem[i - 1])
	expect(cresce and float(ordem[0]) == 0.0 and float(ordem[5]) > float(ordem[2]) and float(ordem[2]) > float(ordem[1]), "mesa e objetos primeiro, depois personagens, parede, chão e por último o exterior")
	expect(Campo.chegada(ev, cfg, Vector2(1500, 400), "prop") > Campo.chegada(ev, cfg, Vector2(700, 400), "prop"), "o que está mais longe é alcançado depois")
	# intensidade
	expect(Campo.intensidade(ev, cfg, c, "prop", -0.1) == 0.0 and Campo.intensidade(ev, cfg, c, "prop", 0.0) == 0.0, "antes de a frente chegar, nada")
	expect(is_equal_approx(Campo.intensidade(ev, cfg, c, "prop", 3.0), 1.0), "alcançado e longe do fim, força total (peso 1)")
	expect(Campo.intensidade(ev, cfg, c, "prop", float(ev["dur"]) - 0.3) < 1.0 and Campo.intensidade(ev, cfg, c, "prop", float(ev["dur"])) == 0.0, "no fim do evento a força cai a zero")
	for k in 100:
		var i := Campo.intensidade(ev, cfg, Vector2(float(k) * 20.0, 300), "exterior", float(k) * 0.08)
		expect(i >= 0.0 and i <= 1.0, "a intensidade fica entre 0 e 1")
	# operadores
	var tam := Vector2(120, 90)
	var ev2 := Campo.novo(cfg, "duas_realidades", Vector2(500, 400), 1.0, 7, 0.0)
	var viu_duplo := false
	var viu_inverter := false
	var viu_limpo := false
	for f in 200:
		var t := 2.0 + float(f) / 12.0
		var a := Campo.operador(ev, cfg, 77, "exterior", 1.0, t, tam)
		var b := Campo.operador(ev, cfg, 77, "exterior", 1.0, t, tam)
		expect(a == b, "mesma semente, mesmo objeto, mesmo quadro: mesma distorção")
		var off: Vector2 = a["off"]
		expect(off == off.round() and absf(off.x) <= 48.0 + 0.5, "deslocamento em pixels inteiros e dentro da amplitude da categoria")
		viu_duplo = viu_duplo or not (Campo.operador(ev2, cfg, 77, "exterior", 1.0, t, tam)["copias"] as Array).is_empty()
		viu_inverter = viu_inverter or bool(a["inverter"])
		viu_limpo = viu_limpo or (a["off"] == Vector2.ZERO and (a["copias"] as Array).is_empty() and not bool(a["inverter"]))
		for cp in Campo.operador(ev2, cfg, 77, "exterior", 1.0, t, tam)["copias"]:
			var o: Vector2 = cp["off"]
			expect(absf(o.x) >= 3.0 and absf(o.x) <= 8.0 and absf(o.y) <= 1.0 and (cp["cor"] as Color).is_equal_approx(Color(Campo.Aranha.PALETA[0], 0.62)) or (cp["cor"] as Color).is_equal_approx(Color(Campo.Aranha.PALETA[1], 0.62)), "a cópia fica fora de registro por poucos pixels, em ciano ou magenta")
		var r := Campo.operador(ev, cfg, 77, "exterior", 1.0, t, tam, true)
		expect(not bool(r["inverter"]), "Reduzir efeitos corta a inversão")
	expect(viu_duplo and viu_inverter and viu_limpo, "o exterior duplica, inverte e tem quadros limpos")
	var variou := false
	for f in 30:
		variou = variou or Campo.operador(ev, cfg, 77, "prop", 1.0, 2.0 + float(f) / 12.0, tam) != Campo.operador(ev, cfg, 78, "prop", 1.0, 2.0 + float(f) / 12.0, tam)
	expect(variou, "objetos diferentes não se mexem iguais")
	expect(Campo.operador(ev, cfg, 77, "prop", 0.0, 3.0, tam)["off"] == Vector2.ZERO, "sem intensidade, sem distorção")
	var sumiu := 0
	for f in 120:
		sumiu += 1 if bool(Campo.operador(ev, cfg, 5 + f, "prop", 1.0, float(ev["dur"]) - 0.9, tam)["sumir"]) else 0
	expect(sumiu > 20 and sumiu < 100, "perto do fim parte dos objetos some (%d de 120)" % sumiu)
	expect(not bool(Campo.operador(ev, cfg, 5, "prop", 1.0, 2.0, tam)["sumir"]), "no meio do evento ninguém some")
	await _no_jogo()
	if falhas > 0:
		push_error("REALIDADE falhou: %d" % falhas)
		quit(1)
		return
	print("REALIDADE ok")
	quit(0)


## No jogo: o gancho do dc_world, os personagens, e a volta ao normal depois do evento.
func _no_jogo() -> void:
	root.size = Vector2i(1280, 720)
	var game: Node = MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 4:
		await process_frame
	game._cancel_gta_cameo()
	var re: Node = game.sistema.realidade
	await process_frame
	expect(re != null and game.dc_world.realidade == re, "o sistema cria a realidade e o dc_world passa a perguntar a ela")
	expect(not re.ativo and re.eventos.is_empty(), "sem evento ela não está ativa")
	var ev: Dictionary = re.disparar("rachadura", Vector2(640, 400), 1.0, 3)
	expect(not ev.is_empty() and re.ativo, "disparar ativa a realidade")
	expect(game.sacrificio.glitch.count_of("rgb_split") >= 1, "o disparo pede o estalo de cor da camada de tela")
	re._process(0.1)
	expect(game.dc_world._layers["wall"].material != null and game.dc_world._layers["wall"].material.shader != null, "com evento as camadas ganham o shader de tinta")
	var fr: Node = game.dc_world.get_node_or_null("frente_realidade")
	expect(fr != null and fr.real == re and fr.z_index > game.dc_world._layers["foreground_fx"].z_index, "a linha de frente existe por cima de todas as camadas do mundo")
	var no := Node2D.new()
	no.draw.connect(func():
		var tex: Texture2D = game.dc_world._ot("desk_a") if game.dc_world.has_method("_ot") else null
		if tex != null:
			_tratou = re.desenhar(no, tex, Rect2(600, 300, 100, 80), Color.WHITE, false, "props")
		else:
			_tratou = true)
	root.add_child(no)
	for i in 30:
		re._process(0.1)
		no.queue_redraw()
		await process_frame
		if _tratou:
			break
	expect(_tratou, "um objeto perto do evento é desenhado pela realidade")
	for i in 6:
		re._process(0.2)
	var a: Dictionary = re.ator("gui", Vector2(660, 360), Vector2(60, 90))
	expect(a.has("off") and a.has("copias"), "o personagem alcançado recebe deslocamento e cópias")
	re.relogio += 20.0
	re._process(0.1)
	expect(not re.ativo and re.eventos.is_empty(), "o evento acaba e some da lista")
	expect(re.ator("gui", Vector2(660, 360), Vector2(60, 90)).is_empty(), "depois do evento o personagem volta ao normal")
	_tratou = false
	no.queue_redraw()
	await process_frame
	expect(not _tratou, "e nenhum objeto é mais redesenhado")
	expect(game.dc_world._layers["wall"].material == null and game.dc_world._layers["props"].material == null, "e o shader sai das camadas (volta ao desenho original)")
	no.queue_free()
	game.queue_free()
	await create_timer(0.3).timeout


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		printerr("FALHOU: " + msg)
