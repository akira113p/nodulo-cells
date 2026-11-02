extends SceneTree

## Final "alguém tem que ficar": alarme na Diretoria, Subsolo liberado, apagão na chegada,
## corredor do Data Center, a antessala (o cenário 3D ao vivo, com a porta 3D no mesmo lugar da
## porta 2D), despedida, o chamado do Núcleo, a quebra para o 3D, epílogo e a cartela FIM.

const MAIN_SCENE := preload("res://scenes/main.tscn")

var failures := 0


func _initialize() -> void:
	var game := MAIN_SCENE.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game._cancel_gta_cameo()
	var s = game.sacrificio
	expect(s != null, "game must own the final sequence")
	if s == null:
		quit(1)
		return
	s.set_process(false)
	var el = game.dc_elevator
	var dc_idx: int = s._room_index("datacenter")
	var room: Dictionary = game.config["salas"][dc_idx]
	expect(String(room.get("id", "")) == "datacenter" and int(room.get("andar", 0)) == -1, "the Data Center is the basement floor")
	expect(el.blocking_mission(dc_idx) == "aprovacao_diretor", "the basement stays locked until the Director challenge")
	expect(el.floors().back() == dc_idx, "the basement is the last button of the elevator panel")

	game.completed_missions["aprovacao_diretor"] = true
	s.start_alarm()
	expect(s.phase == "alarme", "the Director approval ends in the alarm scene")
	expect(String(game.dc_world.room_id) == "gabinete", "the alarm starts in the director's office")
	expect(game.is_player_control_frozen(), "the alarm scene holds the player")
	_run(s, game, 4.6)
	expect(s.line.contains("banco") or s.line.contains("Vinte anos"), "the director explains the database is collapsing")
	expect(s.alarm > 0.5 and s.letterbox > 0.9, "alarm light and cinema bars are on")
	_run(s, game, 18.0)
	expect(s.phase == "descer", "after the speech the intern must go down by himself")
	expect(not game.is_player_control_frozen(), "the player walks to the elevator")
	expect(el.blocking_mission(dc_idx) == "", "the basement opens after the Operations fight")
	expect(s.objective().contains("Subsolo"), "the objective points to the basement")
	expect(s.points_to_elevator(), "the golden arrow points to the elevator")

	game.load_room(dc_idx, 300.0)
	expect(s.phase == "subsolo" and s.subsolo.area_id == "antecamara", "arriving at the basement starts the first Subsolo area")
	expect(s.has_method("cinematic_accent_cue"), "the sacrifice sequence has a dedicated cinematic accent player")
	if s.has_method("cinematic_accent_cue"):
		expect(s.cinematic_accent_cue() == "cinematic/downer_1", "the Data Center blackout layers Downer 1 without cutting apagao")
		expect(s.get("_accent_player").volume_db >= -8.0, "Downer 1 stays close enough to the blackout to be felt")
	s.subsolo.entrar("final", 300.0)
	expect(s.phase == "corredor", "the last area of the Subsolo is the corridor to the Core")
	expect(s.homenagem.modo_atual == "corredor", "the corridor of honor is on in the last area")
	game.player.position.x = 900.0
	_run(s, game, 0.2)
	expect(s.speaker == "Mestre Forja", "Mestre Forja shouts while the intern passes the racks")
	# o apagão da chegada monta o 3D da antessala escondido no escuro
	expect(s.blackout > 0.0 or game.loki_cutscene.stage != null, "arriving in the dark (the 3D is built during the blackout)")
	expect(game.loki_cutscene.stage != null, "the antechamber 3D is ready before the intern gets there")
	# a antessala é o cenário 3D ao vivo, e a porta 3D cai exatamente na porta 2D
	game.camera.position = Vector2(s.DOOR_X - 60.0, 400.0)
	game.camera.zoom = Vector2.ONE * 1.5
	game.camera.reset_smoothing()
	game.camera.force_update_scroll()
	s._update_backdrop()
	var cs = game.loki_cutscene
	expect(cs.backdrop, "the antechamber is the live 3D backdrop")
	var door: Vector3 = cs.stage.sets["antessala"].w(0.0, 0.0, 0.0)
	var texel: Vector2 = cs.backdrop_cam.unproject_position(door)
	var world_x: float = s._bd_rect.position.x + texel.x / 640.0 * s._bd_rect.size.x
	var world_y: float = s._bd_rect.position.y + texel.y / 360.0 * s._bd_rect.size.y
	expect(absf(world_x - s.DOOR_X) < 3.0 and absf(world_y - game.ground_y) < 3.0, "3D door base lands on the 2D door (%.1f, %.1f)" % [world_x, world_y])
	game.player.position.x = 2200.0
	_run(s, game, 0.2)
	expect(s.phase == "despedida", "near the Buddy, in front of the Núcleo door, the farewell begins")
	expect(game.is_player_control_frozen() and s.letterbox > 0.0, "the farewell is a cinematic")
	expect(s.homenagem.modo_atual == "despedida", "the cast stands outside the door in the farewell")
	for p in s.homenagem.posicoes():
		expect(float(p["x"]) < s.DOOR_X - 60.0, "%s stays outside the Núcleo chamber" % p["id"])
	_run(s, game, 10.0)
	expect(s.speaker == "Buddy" or s.speaker == "Estagiário", "the farewell is a conversation")
	expect(absf(game.player.position.x - s.DOOR_X) < 12.0, "he stops in front of the Núcleo door")
	_run(s, game, 6.7)
	var gestando := 0
	for p in s.homenagem.posicoes():
		if float(s.homenagem.membro(p["id"])["gesto_t"]) >= 0.0:
			gestando += 1
	expect(gestando >= 1, "the cast answers the Buddy's thanks with their gestures (%d)" % gestando)
	_run(s, game, 1.9)
	expect(s.charge > 0.5, "the Núcleo calls: the ring lights up and the room shakes")
	if s.has_method("cinematic_accent_cue"):
		expect(s.cinematic_accent_cue() == "cinematic/bass_drop_1", "the Core call layers Bass Drop 1 without cutting nucleo_chamado")
		expect(s.get("_accent_player").volume_db >= -8.0, "Bass Drop 1 stays close enough to the Core call to be felt")
	expect(s.camera_zoom > 1.75, "the camera pushes in on him and the door")
	var flickered := false
	for i in 30:
		_run(s, game, 0.05)
		flickered = flickered or s.hides_player()
	expect(flickered, "the intern flickers between the 2D sprite and his 3D self")
	_run(s, game, 1.0)
	expect(s.phase == "corte", "the 2D scene hands over to 3D")
	expect(s.homenagem.modo_atual == "", "the 2D cast leaves with the 2D scene")
	expect(game.loki_cutscene.is_active, "the 3D scene starts on the cut")
	expect(not game.loki_cutscene.backdrop, "the small backdrop render stops when the 3D takes over")
	game.loki_cutscene.seek(4.0)
	expect(game.loki_cutscene.stage.character.progress < 0.01, "in 3D he still wears the white shirt of the 2D scene")
	expect(game.loki_cutscene.stage.active_name == "antessala", "the 3D starts in the same antechamber")

	game.loki_cutscene.stop_cutscene()
	expect(s.phase == "epilogo", "the end of the 3D scene returns to the 2D epilogue")
	expect(game.completed_missions.has("nucleo_salvo"), "the database is saved")
	game._process(0.0)
	expect(not game.player.visible, "the intern stays inside the Núcleo during the epilogue")
	expect(game.active_npcs.size() == 4, "the coworkers gather at the door")
	expect(s.homenagem.modo_atual == "epilogo", "the cast gathers at the door in the epilogue")
	for p in s.homenagem.posicoes():
		expect(float(p["x"]) < s.DOOR_X - 60.0, "%s stays outside the Núcleo in the epilogue" % p["id"])
	_run(s, game, 21.0)
	expect(s.terminal.size() >= 2 and String(s.terminal.back()).contains("estagiario"), "the intern answers from inside the database")
	expect(s.alarm < 0.05 and s.calm > 0.9, "the alarm is gone")
	_run(s, game, 5.0)
	expect(s.phase == "fim", "the epilogue ends on the FIM card")
	s.skip()
	expect(s.phase == "" and game.game_won, "after the card the game is won and free again")
	expect(s.homenagem.modo_atual == "", "the cast is gone after the end")
	game._process(0.0)
	expect(game.player.visible and not game.is_player_control_frozen(), "control comes back after the end")

	game.queue_free()
	for _frame in range(10):
		await process_frame
	if failures == 0:
		print("SACRIFICIO_FINAL PASS")
		quit(0)
	else:
		push_error("SACRIFICIO_FINAL failed: %d assertion(s)" % failures)
		quit(1)


func _run(s, game, seconds: float) -> void:
	var steps := int(seconds / 0.05)
	for i in steps:
		s._process(0.05)
		game.player.update_player(0.05, game.room_width, game.active_platforms, game.is_player_control_frozen())


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
