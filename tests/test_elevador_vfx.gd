extends SceneTree

# O elevador por cima do jogo (scripts/sistema/elevador_vfx.gd + dc_elevador_poco.gd): a viagem cresce com os andares cruzados sem passar
# de 2,8x; as linhas de velocidade são limitadas e o clarão respeita o intervalo; a planta e a viagem desenham sem erro.

const Vfx := preload("res://scripts/sistema/elevador_vfx.gd")
const Poco := preload("res://scripts/world/dc_elevador_poco.gd")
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
