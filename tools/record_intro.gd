extends SceneTree
## Grava a abertura como o jogador vê: alguns segundos no menu (descendo e voltando a
## seleção), "Iniciar", a cena inteira no quarto e o começo do jogo na recepção.
## Uso: godot --path . --write-movie abertura.avi --fixed-fps 30 --resolution 1280x720 \
##        --script res://tools/record_intro.gd

const MAIN_SCENE := preload("res://scenes/main.tscn")


func _initialize() -> void:
	call_deferred("_run")


func _wait(seconds: float) -> void:
	for i in int(seconds * 30.0):
		await process_frame


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var game := MAIN_SCENE.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game._cancel_gta_cameo()
	game._open_title()
	create_timer(90.0).timeout.connect(quit)
	var title = game.title_screen
	await _wait(2.4)
	title.sel = 1
	title._click()
	await _wait(0.7)
	title.sel = 0
	title._click()
	await _wait(0.9)
	title._choose(0)
	while is_instance_valid(title) and title.is_running():
		await process_frame
	await _wait(4.0)
	quit(0)
