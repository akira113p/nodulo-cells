extends SceneTree
## Joga o Subsolo inteiro por API e grava o vídeo (precisa de janela e do gravador de filme do Godot). Uso:
##   godot --path . --write-movie /tmp/subsolo.avi --fixed-fps 30 --script res://tools/subsolo/capturar_subsolo.gd
## Em cada área o estagiário anda um trecho de verdade (auto_move) e o resto é atalho: o vídeo mostra o percurso, não o tempo todo.

const MAIN_SCENE := preload("res://scenes/main.tscn")
const Mapa := preload("res://scripts/subsolo/subsolo_mapa.gd")

var game: Node
var s: Node
var sub: Node


func _initialize() -> void:
	call_deferred("_run")


func _idx(id: String) -> int:
	var salas: Array = game.config["salas"]
	for i in salas.size():
		if String(salas[i]["id"]) == id:
			return i
	return -1


func _esperar(seg: float) -> void:
	await create_timer(seg).timeout


## anda para a direita por `seg` segundos
func _andar(seg: float) -> void:
	game.player.auto_move = 1.0
	await _esperar(seg)
	game.player.auto_move = 0.0


func _sair(id: String) -> void:
	var a: Dictionary = Mapa.area(id)
	var sd: Dictionary = a["saida"]
	match String(sd["tipo"]):
		"porta":
			game.player.position = Vector2(float(sd["x"]) + 5.0, game.player.position.y)
		"queda":
			game.player.position = Vector2(640.0, float(sd["y"]))
	game.player.velocity = Vector2.ZERO
	await _esperar(0.3)


func _cena() -> void:
	while sub.cena_atual() != "":
		await _esperar(0.25)


func _usar(tipo: String, idx: int) -> void:
	for o in sub.objetos_do_hub():
		if String(o["tipo"]) == tipo and int(o["idx"]) == idx:
			game.player.position = Vector2(float(o["x"]), float(game.ground_y))
			game.player.velocity = Vector2.ZERO
			await _esperar(0.35)
			sub.interagir()
			await _esperar(0.35)
			return


func _run() -> void:
	root.size = Vector2i(1280, 720)
	game = MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()
	s = game.sacrificio
	sub = s.subsolo
	game.completed_missions["aprovacao_diretor"] = true
	s.phase = "descer"
	game.load_room(_idx("datacenter"), 170.0)
	# 1 antecâmara: a cena de entrada (apagão) e um trecho andando
	await _cena()
	await _andar(3.0)
	await _sair("antecamara")
	await _cena()
	# 2 corredor dos racks: faíscas e curtos nos racks, o Mestre Forja não está aqui
	await _andar(6.0)
	await _sair("corredor_racks")
	# 3 poço A: a queda guiada e a descida
	await _cena()
	await _esperar(3.0)
	await _sair("poco_a")
	await _cena()
	# 4 hub: os três puzzles de energia
	var a: Dictionary = Mapa.area("hub")
	for k in a["puzzles"]["energia"]["sequencia"]:
		await _usar("disjuntor", int(k))
	for k in int(a["puzzles"]["backups"]["n"]):
		await _usar("modulo", k)
		await _usar("baia", k)
	for v in a["puzzles"]["resfriamento"]["alvo"]:
		await _usar("valvula", int(v))
	await _cena()
	await _esperar(2.0)
	await _sair("hub")
	# 5 fuga: o fogo atrás dele; corre de verdade um pedaço, depois o atalho
	await _cena()
	await _andar(7.0)
	await _sair("fuga")
	# 6 poço B e a ponte
	await _esperar(3.0)
	await _sair("poco_b")
	# 7 corredor de honra até a despedida
	await _cena()
	game.player.position = Vector2(850.0, float(game.ground_y))
	await _andar(10.5)
	# a despedida espera o fim da cena das distorções; insiste na porta até ela começar
	for i in 600:
		game.player.position.x = 2160.0
		if s.phase == "despedida":
			break
		await _esperar(0.5)
	await _esperar(24.0)
	# 8 cena 3D (a antessala com o elenco) e o epílogo
	if s.phase == "corte":
		await _esperar(15.0)
		game.loki_cutscene.stop_cutscene()
	await _esperar(30.0)
	quit(0)
