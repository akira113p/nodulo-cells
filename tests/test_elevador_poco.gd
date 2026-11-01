extends SceneTree

# Contas puras do poço do elevador (scripts/world/dc_elevador_poco.gd): vibração limitada, fase dos fios, portas que passam e jingles
# de chegada com arquivos que existem; e a viagem do elevador do jogo (durações novas, bloqueio e chegada intactos).

const Poco := preload("res://scripts/world/dc_elevador_poco.gd")
const MAIN_SCENE := preload("res://scenes/main.tscn")

var falhas := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	expect(Poco.vibracao(0.0, 1.234) == Vector2.ZERO, "parado, a cabine não treme")
	var maior := 0.0
	for k in 400:
		maior = maxf(maior, Poco.vibracao(1.0, float(k) * 0.013).length())
	expect(maior > 0.5 and maior <= 2.3, "na velocidade máxima treme pouco (%.2f px)" % maior)
	expect(Poco.vibracao(5.0, 0.7) == Poco.vibracao(1.0, 0.7), "a velocidade passa de 1 e é limitada")
	for v in [0.0, 0.4, 1.0]:
		var f: float = Poco.fase_dos_fios(3.3, v)
		expect(f >= 0.0 and f < 28.0, "a fase dos fios fica no período (v=%.1f → %.2f)" % [v, f])
	expect(Poco.fase_dos_fios(9.0, 0.0) == 0.0, "parado, os fios não andam")
	var portas: Array = Poco.portas_entre(-300.0, 1100.0)
	expect(portas.size() >= 3, "há portas passando em 1400 px (%d)" % portas.size())
	for i in portas.size():
		expect(is_zero_approx(fmod(float(portas[i]), Poco.ESPACO)), "a porta %d fica num múltiplo do espaço" % i)
		if i > 0:
			expect(float(portas[i]) > float(portas[i - 1]), "as portas estão em ordem")
		expect(float(portas[i]) >= -300.0 and float(portas[i]) <= 1100.0, "a porta %d está dentro dos limites" % i)
	for andar in [1, 3, 4]:
		var j: Dictionary = Poco.jingle(andar)
		expect(not j.is_empty() and ResourceLoader.exists(String(j["arquivo"])), "o andar %d tem jingle com arquivo que existe" % andar)
	for andar in [-1, 0, 2, 5]:
		expect(Poco.jingle(andar).is_empty(), "o andar %d não tem jingle" % andar)

	# a viagem do jogo: chega no andar certo e o andar bloqueado continua bloqueado
	var game: Node = MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	var el = game.dc_elevator
	game.completed_missions["cracha_recepcao"] = true
	game.load_room(0, 975.0)
	await process_frame
	el._confirm(2)  # o laboratório ainda está bloqueado
	expect(el.state == "", "andar bloqueado não viaja")
	el._confirm(1)
	expect(el.state == "walk_in", "andar liberado começa a viagem")
	var quadros := 0
	var visto_viajando := false
	while el.state != "" and quadros < 900:
		if el.is_traveling():
			visto_viajando = true
		await process_frame
		quadros += 1
	expect(visto_viajando, "a viagem passou pelo poço")
	expect(game.current_room_idx == 1 and el.state == "", "chegou ao Open Space")
	expect(el.RISE_OUT + el.RISE_IN >= 1.8, "a subida agora leva pelo menos 1,8 s (%.2f)" % (el.RISE_OUT + el.RISE_IN))
	game.queue_free()
	await process_frame
	if falhas > 0:
		push_error("ELEVADOR_POCO falhou: %d" % falhas)
		quit(1)
		return
	print("ELEVADOR_POCO ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
