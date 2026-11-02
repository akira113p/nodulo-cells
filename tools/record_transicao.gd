extends SceneTree
## Grava trechos do final para conferir sem jogar tudo (Movie Maker do Godot):
##   (padrão)   o fim do corredor, a despedida curta, a passagem para o 3D e N s de 3D
##   --completa a chegada no subsolo (apagão), o corredor inteiro e a despedida inteira
##   --epilogo  só o epílogo na antessala e a cartela FIM
## Uso: godot --path . --write-movie x.avi --fixed-fps 30 --resolution 1280x720 \
##        --script res://tools/record_transicao.gd [-- <segundos de 3D> --completa | --epilogo]

const MAIN_SCENE := preload("res://scenes/main.tscn")


func _initialize() -> void:
	call_deferred("_run")


func _wait(seconds: float) -> void:
	for i in int(seconds * 30.0):
		await process_frame


func _key(code: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var game := MAIN_SCENE.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game._cancel_gta_cameo()
	# trava de segurança: nunca grava mais de 3 minutos de vídeo
	create_timer(180.0).timeout.connect(quit)
	var s = game.sacrificio
	var args := OS.get_cmdline_user_args()
	var extra := 6.0
	for a in args:
		if a.is_valid_float():
			extra = float(a)
	if args.has("--epilogo"):
		s.start_from_datacenter(1500.0)
		await _wait(2.0)
		s._begin("corte")
		s.on_cutscene_finished()
		while s.phase != "":
			await process_frame
		await _wait(1.0)
		quit(0)
		return
	var full := args.has("--completa")
	s.start_from_datacenter(300.0 if full else 1500.0)
	await _wait(2.6)
	# anda até a antessala (o Buddy espera na frente da porta do Núcleo); a tecla é apertada de
	# novo a cada quadro porque o Godot solta tudo se a janela perder o foco
	while s.phase == "corredor":
		_key(KEY_D, true)
		await process_frame
	_key(KEY_D, false)
	if not full:
		# pula a conversa até pouco antes do "obrigado" do Buddy
		while s.t < 1.0:
			await process_frame
		s.t = 14.6
	while s.phase == "despedida":
		await process_frame
	await _wait(extra)
	quit(0)
