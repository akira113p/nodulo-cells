extends SceneTree
## Joga o final sozinho, como um jogador: alarme na Diretoria, anda até o elevador, desce ao
## Data Center, atravessa o corredor e vai até a quebra para o 3D. Mede o tempo de cada quadro
## (FPS médio e p1 por fase) e, no modo "quadros", salva PNGs a cada meio segundo.
## Precisa de janela. Uso:
##   godot --path . --script res://tools/glitch/rodar_cena.gd -- <pasta> [fps|quadros|filme] [seed] [v1|v2] [reduzido]
## Com --write-movie <arquivo.avi> o Godot grava o vídeo do percurso inteiro (modo "filme").

const MAIN_SCENE := preload("res://scenes/main.tscn")
const PASSO_QUADROS := 0.5

var out := "/tmp/glitch"
var mode := "fps"
var game: Node
var etapa := "inicio"
var tempos := {}
var ordem: Array[String] = []
var relogio := 0.0
var _proximo_quadro := 0.0
var _tecla := 0
var _fim_em := -1.0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() > 0 else out
	mode = args[1] if args.size() > 1 else mode
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	game = MAIN_SCENE.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game._cancel_gta_cameo()
	for m in ["cracha_recepcao", "dossies_cultura", "notebook_configurado", "celula_dourada", "seguranca_aprovada", "crise_resolvida", "aprovacao_diretor"]:
		game.completed_missions[m] = true
	game.sacrificio.start_alarm()
	etapa = "alarme"


func _process(delta: float) -> bool:
	if game == null or etapa == "inicio":
		return false
	relogio += delta
	if not tempos.has(etapa):
		tempos[etapa] = PackedFloat32Array()
		ordem.append(etapa)
	tempos[etapa].append(delta)
	var s = game.sacrificio
	var px: float = game.player.position.x
	match etapa:
		"alarme":
			if s.phase == "descer":
				etapa = "descer"
		"descer":
			if game.dc_elevator.is_busy():
				_solta()
			elif absf(px - game.dc_elevator.elevator_x()) > 40.0:
				_aperta(KEY_A if px > game.dc_elevator.elevator_x() else KEY_D)
			else:
				_solta()
				if game.dc_elevator.try_open():
					game.dc_elevator._confirm(s._room_index("datacenter"))
			if game.dc_elevator.is_traveling():
				etapa = "elevador"
		"elevador":
			if not game.dc_elevator.is_busy():
				if s.phase == "subsolo":
					s.subsolo.entrar("final", 300.0)
				if s.phase == "corredor":
					etapa = "corredor"
		"corredor":
			_aperta(KEY_D)
			if s.phase == "despedida":
				_solta()
				etapa = "despedida"
		"despedida":
			if s.phase == "corte":
				etapa = "corte"
				_fim_em = relogio + 1.0
		"corte":
			if relogio >= _fim_em:
				_encerra()
				return true
	if mode == "quadros" and relogio >= _proximo_quadro:
		_proximo_quadro = relogio + PASSO_QUADROS
		root.get_texture().get_image().save_png("%s/%06.1f_%s.png" % [out, relogio, etapa])
	if relogio > 240.0:
		push_error("rodar_cena: passou de 240 s em '%s'" % etapa)
		_encerra()
		return true
	return false


func _aperta(tecla: int) -> void:
	if _tecla == tecla:
		return
	_solta()
	_tecla = tecla
	_evento(tecla, true)


func _solta() -> void:
	if _tecla != 0:
		_evento(_tecla, false)
		_tecla = 0


func _evento(tecla: int, apertada: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = tecla
	e.physical_keycode = tecla
	e.pressed = apertada
	Input.parse_input_event(e)


func _encerra() -> void:
	var linhas := PackedStringArray(["etapa,quadros,segundos,fps_medio,fps_p1,pior_ms"])
	var todos := PackedFloat32Array()
	for nome in ordem:
		var d: PackedFloat32Array = tempos[nome]
		todos.append_array(d)
		linhas.append(_linha(nome, d))
	linhas.append(_linha("total", todos))
	var texto := "\n".join(linhas) + "\n"
	print(texto)
	var f := FileAccess.open(out + "/fps.csv", FileAccess.WRITE)
	f.store_string(texto)


func _linha(nome: String, d: PackedFloat32Array) -> String:
	if d.is_empty():
		return "%s,0,0,0,0,0" % nome
	var soma := 0.0
	for x in d:
		soma += x
	var ord := d.duplicate()
	ord.sort()
	var p99: float = ord[mini(ord.size() - 1, int(ord.size() * 0.99))]
	return "%s,%d,%.2f,%.1f,%.1f,%.1f" % [nome, d.size(), soma, d.size() / soma, 1.0 / p99, ord[ord.size() - 1] * 1000.0]
