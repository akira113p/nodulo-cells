extends SceneTree
## Grava a visita do CJ à recepção em tempo de jogo (as voltas em pânico, os sustos, o salto
## pela janela com os cacos 3D e o "RESPEITO +"), para revisar o vídeo inteiro.
## Uso: godot --path . --write-movie cj.avi --fixed-fps 30 --resolution 1280x720 \
##        --script res://tools/record_gta_cameo.gd

const MAIN_SCENE := preload("res://scenes/main.tscn")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var game := MAIN_SCENE.instantiate()
	root.add_child(game)
	# em --script o jogo começa direto na recepção com a cena do CJ
	for i in range(int(13.5 * 30.0)):
		await process_frame
	quit(0)
