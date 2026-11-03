extends SceneTree

# A seta-guia (scripts/sistema/guia.gd): a sala do labirinto pela posição, o próximo passo do caminho até a saída, o alvo em cada caso (porta,
# poço para cima, buraco para baixo, saída), a saída fechada sem seta, e no jogo a seta da recepção aponta para quem dá o crachá.

const Guia := preload("res://scripts/sistema/guia.gd")
const Gerador := preload("res://scripts/subsolo/subsolo_gerador.gd")
const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")
const MAIN_SCENE := preload("res://scenes/main.tscn")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	expect(Guia.celula(Vector2(600, 2070)) == Vector2i(0, 2) and Guia.celula(Vector2(1800, 1350)) == Vector2i(1, 1) and Guia.celula(Vector2(5000, 630)) == Vector2i(4, 0), "a sala pela posição dos pés")
	expect(Guia.celula(Vector2(600, 1470)) == Vector2i(0, 2), "no degrau mais alto ainda é a sala de baixo")
	# labirinto em S: (0,2) sobe para (0,1), anda até (4,1) e desce para (4,2)
	var liga := {}
	for k in ["0,1|0,2", "0,1|1,1", "1,1|2,1", "2,1|3,1", "3,1|4,1", "4,1|4,2"]:
		liga[k] = true
	expect(Guia.proximo_passo(liga, Vector2i(0, 2), Vector2i(4, 2)) == Vector2i(0, 1), "da primeira sala, o caminho sobe")
	expect(Guia.proximo_passo(liga, Vector2i(2, 1), Vector2i(4, 2)) == Vector2i(3, 1), "no meio, segue para a direita")
	expect(Guia.proximo_passo(liga, Vector2i(4, 1), Vector2i(4, 2)) == Vector2i(4, 2), "na última de cima, desce")
	expect(Guia.proximo_passo({}, Vector2i(0, 2), Vector2i(4, 2)) == Vector2i(0, 2), "sem caminho, fica onde está")
	var area := {"ground_y": 2070, "saida": {"tipo": "porta", "x": 5850, "para": "poco_a"}, "grade": {"ligacoes": liga.keys()}}
	expect(Guia.alvo_subsolo(area, Vector2(600, 2070)) == Vector2(600, Gerador.y_chao(1) - 40.0), "para subir, a seta vai ao buraco do teto")
	expect(Guia.alvo_subsolo(area, Vector2(2500, 1350)) == Vector2(3600, Gerador.y_chao(1) - 80.0), "para o lado, a seta vai à porta da parede")
	expect(Guia.alvo_subsolo(area, Vector2(5000, 1350)) == Vector2(5400, Gerador.y_chao(1) + 40.0), "para descer, a seta vai ao buraco do chão")
	expect(Guia.alvo_subsolo(area, Vector2(5000, 2070)) == Vector2(5850, 1990), "na sala da saída, a seta vai à porta")
	expect(Guia.alvo_subsolo({"ground_y": 570, "saida": {"tipo": "porta", "x": 3100, "requer": "hub_completo"}}, Vector2(100, 570)) == null, "saída fechada, sem seta")
	expect(Guia.alvo_subsolo({"ground_y": 570, "saida": {"tipo": "porta", "x": 3100}}, Vector2(100, 570)) == Vector2(3100, 490), "área comum, a seta vai à saída")
	for sem in range(1, 21):  # seguindo a seta de sala em sala chega-se à saída
		var a := Gerador.labirinto(sem, Mapa.area("corredor_racks"))
		var l := {}
		for k in a["grade"]["ligacoes"]:
			l[String(k)] = true
		var cel := Vector2i(0, 2)
		for passo in 20:
			if cel == Vector2i(4, 2):
				break
			cel = Guia.proximo_passo(l, cel, Vector2i(4, 2))
		expect(cel == Vector2i(4, 2), "seguindo a seta chega na saída (semente %d)" % sem)
	await _no_jogo()
	if falhas > 0:
		push_error("GUIA falhou: %d" % falhas)
		quit(1)
		return
	print("GUIA ok")
	quit(0)


func _no_jogo() -> void:
	root.size = Vector2i(1280, 720)
	var game: Node = MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 4:
		await process_frame
	game._cancel_gta_cameo()
	game.completed_missions.clear()
	game.load_room(0, 140.0)
	for i in 3:
		await process_frame
	var g = game.sistema.guia
	expect(g != null, "o sistema cria a seta")
	var rec := {}
	for n in game.active_npcs:
		if String(n.get("missao_id", "")) == "cracha_recepcao":
			rec = n
	var a = g.alvo()
	expect(not rec.is_empty() and a is Vector2 and is_equal_approx((a as Vector2).x, float(rec["x"])), "na recepção a seta aponta para quem dá o crachá (%s)" % str(a))
	game.dialogue_active = true
	expect(g.alvo() == null, "durante a fala a seta some")
	game.dialogue_active = false
	game.queue_free()
	await create_timer(0.3).timeout


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		printerr("FALHOU: " + msg)
