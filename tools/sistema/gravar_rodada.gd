extends SceneTree
## Grava, como um jogador, os trechos da quinta rodada (precisa de janela; o vídeo sai com o áudio do jogo). Não mexe no save nem nas opções.
## Uso (o .avi vira mp4 com o ffmpeg):
##   godot --path . --write-movie /tmp/x.avi --fixed-fps 30 --resolution 1280x720 --script res://tools/sistema/gravar_rodada.gd -- elevador
##   godot --path . --write-movie /tmp/x.avi --fixed-fps 30 --resolution 1280x720 --script res://tools/sistema/gravar_rodada.gd -- subsolo
## elevador: Recepção, painel (planta), sobe ao 4º andar com a viagem inteira.
## subsolo: Diretoria, desce ao Subsolo, chegada com o elevador no lugar, e o glitch rolando sozinho (os efeitos pedidos pelo jogo são contados).

const MAIN := preload("res://scenes/main.tscn")
const TODAS := ["cracha_recepcao", "dossies_cultura", "notebook_configurado", "celula_dourada", "seguranca_aprovada", "crise_resolvida"]

var game: Node
var efeitos := {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var modo := args[0] if args.size() > 0 else "elevador"
	root.size = Vector2i(1280, 720)
	game = MAIN.instantiate()
	root.add_child(game)
	for i in 5:
		await process_frame
	game._cancel_gta_cameo()
	game.sistema.grava_opcoes = false
	game.sistema.autosave_ativo = false
	for m in TODAS:
		game.completed_missions[m] = true
	match modo:
		"elevador":
			await _elevador()
		"subsolo":
			await _subsolo()
		"personagem":
			await _personagem()
	game.queue_free()
	await create_timer(0.3).timeout
	quit(0)


func _tecla(code: int) -> void:
	for apertado in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = apertado
		Input.parse_input_event(e)
		await process_frame


## Abre o painel, escolhe o andar apertando W ou S (a lista vai do 5º andar ao Subsolo) e confirma com E; espera a viagem acabar.
func _viajar(passos: int, tecla: int) -> void:
	var el = game.dc_elevator
	el.try_open()
	await create_timer(1.8).timeout
	for i in passos:
		await _tecla(tecla)
		await create_timer(0.4).timeout
	await create_timer(0.8).timeout
	await _tecla(KEY_E)
	var teto := 0.0
	while el.state != "" and teto < 40.0:
		await process_frame
		teto += 1.0 / 30.0
	print("GRAVAR viagem terminou em andar ", el.floor_of(game.current_room_idx), " (", teto, " s)")


func _elevador() -> void:
	var el = game.dc_elevator
	game.player.position.x = el.elevator_x() - 30.0
	await create_timer(1.0).timeout
	await _viajar(4, KEY_W)  # da Recepção (índice 5) ao 4º andar (índice 1)
	await create_timer(2.0).timeout


func _subsolo() -> void:
	var sac = game.sacrificio
	game.completed_missions["aprovacao_diretor"] = true
	game.load_room(5, 200.0)
	await create_timer(0.5).timeout
	sac._begin("descer")
	sac.glitch.effect_started.connect(func(fx): efeitos[String(fx.id)] = int(efeitos.get(String(fx.id), 0)) + 1)
	await create_timer(1.0).timeout
	await _viajar(6, KEY_S)  # do 5º andar (índice 0) ao Subsolo (índice 6)
	var g = sac.glitch
	game.player.auto_move = 1.0
	for k in 28:
		await create_timer(1.0).timeout
		if k == 7:
			game.player.auto_move = 0.0
		print("GRAVAR t=%2d fase=%s area=%s ato=%s intensidade=%.2f ativos=%d" % [k + 1, sac.phase, sac.subsolo.area_id, String(g.director.act.get("id", "-")), g.intensity, g.active.size()])
	print("GRAVAR efeitos pedidos: ", efeitos)
	print("GRAVAR sons de glitch tocados: ", game.sistema.sfx_glitch.tocados)


## Só a chegada ao Subsolo e o estagiário de perto: grava em `args[1]` uma linha por quadro (quadro, força do glitch do personagem, onde ele
## está na tela), para recortar o vídeo em volta dele com o ffmpeg.
func _personagem() -> void:
	var args := OS.get_cmdline_user_args()
	var sac = game.sacrificio
	game.completed_missions["aprovacao_diretor"] = true
	game.load_room(5, 200.0)
	await create_timer(0.5).timeout
	sac._begin("descer")
	await create_timer(0.5).timeout
	game.load_room(6, 170.0)
	var g = sac.glitch
	var log := FileAccess.open(args[1], FileAccess.WRITE) if args.size() > 1 else null
	game.player.auto_move = 1.0
	for q in 30 * 16:
		await process_frame
		if q == 30 * 3:
			game.player.auto_move = 0.0
		var pos: Vector2 = game.player.get_global_transform_with_canvas().origin
		if log != null:
			log.store_line("%d,%.2f,%d,%d,%.2f" % [q, g.amp("spider_verse"), int(pos.x), int(pos.y), g.intensity])
	print("GRAVAR sons de glitch tocados: ", game.sistema.sfx_glitch.tocados)

