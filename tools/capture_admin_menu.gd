extends SceneTree
## Captura o menu de admin (F1) aberto nas abas Etapas e Boss.
## Uso: godot --path . --script res://tools/capture_admin_menu.gd -- <pasta>

const MAIN_SCENE := preload("res://scenes/main.tscn")


func _initialize() -> void:
	call_deferred("_run")


func _shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("ADMIN CAPTURE ", path)


func _key(admin, code: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	admin._input(ev)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ProjectSettings.globalize_path("res://artifacts/admin_menu")
	DirAccess.make_dir_recursive_absolute(out)
	var game := MAIN_SCENE.instantiate()
	root.add_child(game)
	for _i in range(4):
		await process_frame
	game._cancel_gta_cameo()
	game.admin_goto_floor(6)
	for _i in range(20):
		await process_frame
	_key(game.admin_menu, KEY_F1)
	await _shot(out + "/admin_etapas.png")
	for _i in range(3):
		_key(game.admin_menu, KEY_RIGHT)
	_key(game.admin_menu, KEY_DOWN)
	await _shot(out + "/admin_boss.png")
	paused = false
	quit(0)
