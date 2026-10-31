extends SceneTree

# O Subsolo em 7 áreas (data/subsolo_mapa.json), o DcSubsolo dentro do dc_sacrificio e a câmera vertical.

const MAIN_SCENE := preload("res://scenes/main.tscn")
const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")
const ORDEM := ["antecamara", "corredor_racks", "poco_a", "hub", "fuga", "poco_b", "final"]

var falhas := 0
var game: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	_mapa()
	game = MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	_alcance()
	await _cena()
	game.queue_free()
	await process_frame
	Mapa.esvaziar_cache()
	await create_timer(0.3).timeout
	if falhas > 0:
		push_error("SUBSOLO_MAPA falhou: %d" % falhas)
		quit(1)
		return
	print("SUBSOLO_MAPA ok")
	quit(0)


func _mapa() -> void:
	var m: Dictionary = Mapa.carregar()
	expect(m["ordem"] == ORDEM, "as 7 áreas na ordem fixa: %s" % str(m["ordem"]))
	for id in ORDEM:
		var a: Dictionary = Mapa.area(id)
		expect(not a.is_empty(), "área %s existe" % id)
		if a.is_empty():
			continue
		for k in ["largura", "altura", "ground_y", "spawn", "plataformas", "checkpoints", "objetivo"]:
			expect(a.has(k), "%s tem '%s'" % [id, k])
		expect(float(a["largura"]) >= 1280.0 and float(a["altura"]) >= 720.0, "%s tem pelo menos uma tela" % id)
		expect(bool(a.get("abismo", false)) or float(a["ground_y"]) <= float(a["altura"]), "%s: chão dentro do mundo (ou abismo declarado)" % id)
		for p in a["plataformas"]:
			expect(float(p["top_y"]) >= 0.0 and float(p["top_y"]) <= float(a["altura"]) and float(p["half_w"]) > 0.0, "%s: plataforma válida %s" % [id, str(p)])
			expect(float(p["x"]) - float(p["half_w"]) >= 0.0 and float(p["x"]) + float(p["half_w"]) <= float(a["largura"]), "%s: plataforma dentro da largura %s" % [id, str(p)])
		for c in a["checkpoints"]:
			expect(float(c) >= 0.0 and float(c) <= float(a["largura"]), "%s: checkpoint dentro da largura" % id)
		if id != "final":
			var s: Dictionary = a.get("saida", {})
			expect(not s.is_empty() and ORDEM.has(String(s.get("para", ""))), "%s tem saída para uma área real" % id)
			expect(String(s.get("tipo", "")) in ["porta", "queda", "ponte", "elevador"], "%s: tipo de saída válido" % id)
		else:
			expect(bool(a.get("usa_dc_world", false)) and float(a["largura"]) == 3360.0, "final é o corredor atual (3360 px, usa o dc_world)")
	expect(float(Mapa.area("poco_a")["altura"]) > 720.0 and float(Mapa.area("poco_b")["altura"]) > 720.0, "os dois poços são mais altos que a tela")


## Alcance do pulo do estagiário, calculado dos próprios parâmetros do jogador (pulo + pulo duplo).
func _alcance() -> void:
	var p = game.player
	var g: float = p.gravity
	var h1: float = p.jump_force * p.jump_force / (2.0 * g)
	var h2: float = p.double_jump_force * p.double_jump_force / (2.0 * g)
	var subida: float = (h1 + h2) * 0.85
	var voo: float = (2.0 * absf(p.jump_force) + 2.0 * absf(p.double_jump_force)) / g
	var vao: float = p.run_speed * voo * 0.85
	expect(subida > 100.0 and vao > 200.0, "calibração do pulo (subida %.0f, vão %.0f)" % [subida, vao])
	for id in ORDEM:
		var a: Dictionary = Mapa.area(id)
		if a.is_empty():
			continue
		var pl: Array = a["plataformas"]
		var spawn: Array = a["spawn"]
		var ante := {"x": float(spawn[0]), "top_y": float(spawn[1]), "half_w": 0.0}
		for p2 in pl:
			var sobe: float = float(ante["top_y"]) - float(p2["top_y"])
			var gap: float = maxf(0.0, absf(float(p2["x"]) - float(ante["x"])) - float(p2["half_w"]) - float(ante["half_w"]))
			expect(sobe <= subida, "%s: degrau de %.0f px alto demais (limite %.0f) em x=%s" % [id, sobe, subida, str(p2["x"])])
			expect(gap <= vao, "%s: vão de %.0f px largo demais (limite %.0f) em x=%s" % [id, gap, vao, str(p2["x"])])
			ante = p2


func _cena() -> void:
	var s = game.sacrificio
	expect(s != null and s.get("subsolo") != null, "o dc_sacrificio cria o DcSubsolo")
	if s == null or s.get("subsolo") == null:
		return
	var sub = s.subsolo
	var a: Dictionary = Mapa.area("poco_a")
	sub.entrar("poco_a")
	expect(sub.area_id == "poco_a" and sub.ativo(), "entrar põe a área ativa")
	expect(game.room_width == float(a["largura"]), "room_width da área (%s)" % str(game.room_width))
	expect(game.player.ground_y == float(a["ground_y"]) and game.ground_y == float(a["ground_y"]), "chão da área")
	expect(s.world_h == float(a["altura"]), "world_h da câmera = altura da área")
	expect(game.active_platforms.size() == (a["plataformas"] as Array).size(), "as plataformas da área viram as do jogo")
	expect(game.player.position == Vector2(float(a["spawn"][0]), float(a["spawn"][1])), "spawn da área (%s)" % str(game.player.position))
	expect(not game.dc_world.visible, "o dc_world fica escondido nas áreas do Subsolo")

	var vistos := []
	sub.area_entrada.connect(func(id): vistos.append(id))
	sub.entrar("hub")
	expect(vistos == ["hub"], "area_entrada emite o id")

	sub.entrar("final")
	expect(s.world_h == 720.0 and game.dc_world.visible and game.room_width == 3360.0, "final devolve o mundo normal")
	expect(s.phase == "corredor", "chegar na área final começa a fase corredor (%s)" % s.phase)

	# a câmera de cinema deixa o Y passar de 720 quando o mundo é mais alto
	sub.entrar("poco_a")
	var baixo: Dictionary = (a["plataformas"] as Array)[6]
	game.player.position = Vector2(float(baixo["x"]), float(baixo["top_y"]))
	await create_timer(2.0).timeout
	expect(game.camera.position.y > 900.0, "a câmera segue o jogador para baixo no poço (y=%.0f)" % game.camera.position.y)
	sub.entrar("final")
	for i in 30:
		await process_frame


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
