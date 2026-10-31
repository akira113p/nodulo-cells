extends SceneTree

# O Subsolo jogado por API: chegada do elevador, antecâmara → corredor dos racks → poço A, colapso por tempo,
# checkpoint, reinício, voz do Mestre Forja e a saída ao trocar de andar.

const MAIN_SCENE := preload("res://scenes/main.tscn")
const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")

var falhas := 0
var game: Node
var s: Node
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
	s = game.sacrificio
	sub = s.subsolo
	for secao in ["_chegada", "_transicoes", "_colapso", "_checkpoint", "_voz_do_forja", "_mudar_de_sala"]:
		var r = await call(secao)
		if r != true:
			expect(false, "seção %s não terminou (erro de script?)" % secao)
	game.queue_free()
	await process_frame
	Mapa.esvaziar_cache()
	await create_timer(0.3).timeout
	if falhas > 0:
		push_error("SUBSOLO_FLUXO falhou: %d" % falhas)
		quit(1)
		return
	print("SUBSOLO_FLUXO ok")
	quit(0)


func _idx(id: String) -> int:
	var salas: Array = game.config["salas"]
	for i in salas.size():
		if String(salas[i]["id"]) == id:
			return i
	return -1


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _chegada() -> bool:
	game.completed_missions["aprovacao_diretor"] = true
	s.phase = "descer"
	game.load_room(_idx("datacenter"), 170.0)
	expect(s.phase == "subsolo" and sub.area_id == "antecamara", "chegar ao Subsolo começa na antecâmara (%s / %s)" % [s.phase, sub.area_id])
	expect(s.objective() == String(Mapa.area("antecamara")["objetivo"]), "o objetivo é o da área")
	expect(sub.cena_atual() == "entrada" and game.is_player_control_frozen(), "a cena de entrada segura o jogador")
	sub.pular_cena()
	expect(not game.is_player_control_frozen(), "pulada a cena, o jogador está solto")
	await _frames(5)
	expect(not game.dc_world.visible, "o dc_world continua escondido depois de alguns quadros")
	return true


func _transicoes() -> bool:
	var a: Dictionary = Mapa.area("antecamara")
	game.player.position.x = float(a["saida"]["x"]) + 5.0
	await _frames(3)
	expect(sub.area_id == "corredor_racks", "passar da porta leva ao corredor dos racks (%s)" % sub.area_id)
	var b: Dictionary = Mapa.area("corredor_racks")
	game.player.position.x = float(b["saida"]["x"]) + 5.0
	await _frames(3)
	expect(sub.area_id == "poco_a", "passar da porta leva ao poço A (%s)" % sub.area_id)
	# cair até o chão do poço leva ao hub, sem softlock
	var c: Dictionary = Mapa.area("poco_a")
	game.player.position = Vector2(640.0, float(c["ground_y"]))
	await _frames(3)
	expect(sub.area_id == "hub", "chegar ao chão do poço leva ao hub (%s)" % sub.area_id)
	return true


func _colapso() -> bool:
	sub.entrar("poco_a")
	var c: Dictionary = Mapa.area("poco_a")
	var cai: Dictionary = c["plataformas"][1]
	var tempo := float(cai["colapsa_em"])
	var existe := func() -> bool:
		for p in game.active_platforms:
			if is_equal_approx(float(p["x"]), float(cai["x"])) and is_equal_approx(float(p["top_y"]), float(cai["top_y"])):
				return true
		return false
	expect(existe.call(), "a plataforma que cai existe no começo")
	sub._t_area = tempo - 0.3
	await _frames(4)
	expect(existe.call(), "ainda existe 0,3 s antes")
	sub._t_area = tempo + 0.1
	await _frames(4)
	expect(not existe.call(), "some no tempo marcado")
	sub.entrar("poco_a")
	expect(existe.call(), "entrar de novo na área recria a plataforma")
	return true


func _checkpoint() -> bool:
	sub.entrar("corredor_racks")
	game.player.position = Vector2(1700.0, float(game.ground_y))
	game.player.velocity = Vector2.ZERO
	await _frames(6)
	expect(is_equal_approx(sub.checkpoint.x, 1650.0), "passar do checkpoint o grava (%s)" % str(sub.checkpoint))
	game.player.position = Vector2(2000.0, 200.0)
	game.player.velocity = Vector2(120.0, -300.0)
	sub.reiniciar_no_checkpoint()
	expect(game.player.position == sub.checkpoint and game.player.velocity == Vector2.ZERO, "reiniciar devolve ao checkpoint parado")
	return true


func _voz_do_forja() -> bool:
	sub.entrar("corredor_racks")
	s.speaker = ""
	game.player.position.x = 900.0
	await _frames(4)
	expect(s.speaker == "Mestre Forja", "o Mestre Forja avisa no corredor dos racks (%s)" % s.speaker)
	return true


func _mudar_de_sala() -> bool:
	sub.entrar("poco_a")
	game.load_room(_idx("laboratorio"), 300.0)
	await _frames(3)
	expect(sub.area_id == "" and game.dc_world.visible and s.world_h == 720.0, "trocar de andar encerra o Subsolo")
	expect(game.ground_y == 570.0 and game.player.ground_y == 570.0, "o chão volta ao normal")
	expect(not sub._cena.visible, "a camada das áreas some")
	return true


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
