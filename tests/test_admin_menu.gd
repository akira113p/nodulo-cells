extends SceneTree
## Menu de admin (F1): pausa o jogo, pula andares e mexe em missões.

const MAIN_SCENE := preload("res://scenes/main.tscn")

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var game := MAIN_SCENE.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game._cancel_gta_cameo()
	var admin = game.admin_menu
	expect(admin != null and not admin.is_open(), "menu de admin existe e começa fechado")

	var f1 := InputEventKey.new()
	f1.keycode = KEY_F1
	f1.pressed = true
	game.dialogue_active = true
	admin._input(f1)
	expect(admin.is_open() and paused, "F1 abre o menu e pausa o jogo")
	admin._input(f1)
	expect(not admin.is_open() and not paused, "F1 de novo fecha e despausa")
	expect(game.dialogue_active, "abrir o menu no meio do diálogo não encerra o diálogo")
	game.dialogue_active = false

	expect(admin.tab_names() == ["Etapas", "Missões", "Cenas", "Jogador"], "quatro abas")

	game.admin_goto_floor(5)
	expect(String(game.config.salas[game.current_room_idx].id) == "gabinete", "Etapas leva à Diretoria, o último andar")
	for i in range(5):
		var unlock := String(game.config.salas[i].get("libera", ""))
		expect(bool(game.completed_missions.get(unlock, false)), "missão %s concluída ao pular" % unlock)
	game.admin_set_mission("crise_resolvida", false)
	expect(not game.completed_missions.has("crise_resolvida"), "Missões desmarca uma missão")

	admin.set_game_speed(0.5)
	expect(is_equal_approx(Engine.time_scale, 0.5), "velocidade do jogo 0,5×")
	admin.set_game_speed(1.0)
	game.queue_free()
	await process_frame
	finish()


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func finish() -> void:
	paused = false
	Engine.time_scale = 1.0
	if failures == 0:
		print("ADMIN_MENU PASS")
		quit(0)
	else:
		quit(1)
