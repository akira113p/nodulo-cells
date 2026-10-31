extends SceneTree

# A fuga em chamas: frente de fogo, explosões e colapsos como função do tempo, sempre possível de vencer
# (SubsoloFuga, estado puro) e a integração no DcSubsolo (falha volta ao checkpoint sem softlock).

const MAIN_SCENE := preload("res://scenes/main.tscn")
const Fuga := preload("res://scripts/subsolo/subsolo_fuga.gd")
const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")

var falhas := 0
var game: Node
var sub: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	game = MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	sub = game.sacrificio.subsolo
	var vel: float = game.player.run_speed
	_modelo(vel)
	await _integracao(vel)
	game.queue_free()
	await process_frame
	Mapa.esvaziar_cache()
	await create_timer(0.3).timeout
	if falhas > 0:
		push_error("SUBSOLO_FUGA falhou: %d" % falhas)
		quit(1)
		return
	print("SUBSOLO_FUGA ok")
	quit(0)


func _alcance_vao() -> float:
	var p = game.player
	var voo: float = (2.0 * absf(p.jump_force) + 2.0 * absf(p.double_jump_force)) / p.gravity
	return p.run_speed * voo * 0.85


func _modelo(vel: float) -> void:
	var a: Dictionary = Mapa.area("fuga")
	var f1 = Fuga.new(a, vel, 7)
	var f2 = Fuga.new(a, vel, 7)
	var f3 = Fuga.new(a, vel, 8)
	expect(f1.explosoes() == f2.explosoes() and f1.colapsos() == f2.colapsos(), "mesma semente, mesmos eventos")
	expect(f1.explosoes() != f3.explosoes(), "semente diferente, explosões diferentes")
	expect(f1.explosoes().size() >= 5, "pelo menos 5 explosões")
	# o fogo anda sempre para frente e nunca passa de 70% da corrida
	var ant: float = f1.fogo_x(0.0)
	var t := 0.1
	while t <= 40.0:
		var x: float = f1.fogo_x(t)
		expect(x > ant, "o fogo avança em t=%.1f" % t)
		expect((x - ant) / 0.1 <= 0.7 * vel + 0.001, "o fogo não passa de 70%% da corrida em t=%.1f" % t)
		ant = x
		t += 0.1
	# um corredor à velocidade máxima nunca é pego; parado, é
	var sp: Array = a["spawn"]
	var fim := (float((a["saida"] as Dictionary)["x"]) - float(sp[0])) / vel
	t = 0.0
	var pego := false
	while t <= fim:
		if f1.atingido(Vector2(float(sp[0]) + vel * t, 400.0), t):
			pego = true
		t += 0.05
	expect(not pego, "o corredor à velocidade máxima nunca é atingido")
	var parado := false
	t = 0.0
	while t <= 40.0:
		if f1.atingido(Vector2(float(sp[0]), 400.0), t):
			parado = true
		t += 0.05
	expect(parado, "quem fica parado é atingido")
	# colapsos: em ordem da rota e nunca deixam o caminho à frente sem ligação
	var col: Array = f1.colapsos()
	var pl: Array = a["plataformas"]
	expect(col.size() == pl.size(), "todas as plataformas da fuga têm hora de colapso")
	var vao := _alcance_vao()
	var tempo_ant := -1.0
	for c in col:
		expect(float(c["t"]) >= tempo_ant, "colapsos em ordem do tempo")
		tempo_ant = float(c["t"])
		var i: int = int(c["plataforma"])
		for j in range(i + 1, pl.size() - 1):
			var gap: float = absf(float(pl[j + 1]["x"]) - float(pl[j]["x"])) - float(pl[j]["half_w"]) - float(pl[j + 1]["half_w"])
			expect(gap <= vao, "depois do colapso %d, o vão %d→%d ainda é pulável" % [i, j, j + 1])
		var ultima: Dictionary = pl[pl.size() - 1]
		expect(float((a["saida"] as Dictionary)["x"]) - (float(ultima["x"]) + float(ultima["half_w"])) <= vao, "a última plataforma alcança a saída")
		if i + 1 < pl.size():
			expect(float(pl[i + 1]["x"]) > float(pl[i]["x"]), "a rota cresce em x")


func _integracao(vel: float) -> void:
	var a: Dictionary = Mapa.area("fuga")
	sub.entrar("fuga")
	expect(sub.fuga != null, "entrar na fuga cria a SubsoloFuga")
	# o fogo alcança quem ficou para trás: volta ao checkpoint com o fogo recuado, sem softlock
	sub.checkpoint = Vector2(float(a["plataformas"][3]["x"]), float(a["plataformas"][3]["top_y"]))
	sub._t_fuga = 14.0
	sub._aplicar_colapsos()
	game.player.position = Vector2(300.0, 480.0)
	await process_frame
	await process_frame
	expect(game.player.position.distance_to(sub.checkpoint) < 4.0, "atingido volta ao checkpoint (%s)" % str(game.player.position))
	expect(sub.fuga.fogo_x(sub._t_fuga) <= sub.checkpoint.x - 300.0, "o fogo recua para trás do checkpoint (%.0f)" % sub.fuga.fogo_x(sub._t_fuga))
	var ainda := false
	for p in game.active_platforms:
		if is_equal_approx(float(p["x"]), sub.checkpoint.x) and is_equal_approx(float(p["top_y"]), sub.checkpoint.y):
			ainda = true
	expect(ainda, "a plataforma do checkpoint existe de novo")
	# cair no abismo também volta ao checkpoint
	game.player.position = Vector2(sub.checkpoint.x + 40.0, 1000.0)
	await process_frame
	await process_frame
	expect(game.player.position.distance_to(sub.checkpoint) < 4.0, "cair no abismo volta ao checkpoint")
	# ponte do poço B: some depois de pisada, as da frente continuam
	sub.entrar("poco_b")
	var b: Dictionary = Mapa.area("poco_b")
	var planks: Array = (b["plataformas"] as Array).slice(-5)
	game.player.position = Vector2(float(planks[0]["x"]), float(planks[0]["top_y"]))
	game.player.velocity = Vector2.ZERO
	await create_timer(1.6).timeout
	var existe := func(pp: Dictionary) -> bool:
		for p in game.active_platforms:
			if is_equal_approx(float(p["x"]), float(pp["x"])) and is_equal_approx(float(p["top_y"]), float(pp["top_y"])):
				return true
		return false
	expect(not existe.call(planks[0]), "a tábua pisada some")
	expect(existe.call(planks[1]), "a tábua da frente continua")


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
