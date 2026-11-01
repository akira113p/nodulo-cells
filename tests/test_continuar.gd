extends SceneTree

# O menu principal com save (scripts/intro/intro_quarto.gd + scripts/sistema/sistema.gd): sem save o menu começa em Iniciar; com save
# aparecem Continuar, Novo jogo e Opções; Continuar pula a abertura e põe o estagiário no andar salvo; Novo jogo apaga o save.

const Salvar := preload("res://scripts/sistema/salvar.gd")
const MAIN_SCENE := preload("res://scenes/main.tscn")
const SAVE := "user://save_continuar.cfg"

var falhas := 0
var game: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	Salvar.caminho_atual = SAVE
	Salvar.apagar()
	game = MAIN_SCENE.instantiate()
	root.add_child(game)
	for i in 3:
		await process_frame
	game._cancel_gta_cameo()

	game._open_title()
	for i in 4:
		await process_frame
	var titulo = game.title_screen
	titulo.start_menu()
	expect(titulo.menu_items[0] == "Iniciar" and "Opções" in titulo.menu_items and not ("Continuar" in titulo.menu_items), "sem save o menu começa em Iniciar e tem Opções")
	game.title_screen.queue_free()
	game.title_screen = null
	await process_frame

	# com um save de verdade
	game.completed_missions = {"cracha_recepcao": true, "notebook_configurado": true}
	game.collected_items = {"dossie_cultura": true}
	game.dossies_coletados = 1
	var salao := 1
	game.load_room(salao, 230.0)
	expect(game.sistema.salvar_agora() and Salvar.existe(), "grava o save")
	game.completed_missions = {}
	game.collected_items = {}
	game.dossies_coletados = 0
	game.load_room(0, 140.0)
	game._open_title()
	for i in 4:
		await process_frame
	titulo = game.title_screen
	titulo.start_menu()
	expect(titulo.menu_items[0] == "Continuar" and "Novo jogo" in titulo.menu_items and "Opções" in titulo.menu_items, "com save o menu mostra Continuar, Novo jogo e Opções")
	titulo.sel = 0
	titulo._choose(0)
	await process_frame
	expect(game.title_screen == null, "Continuar fecha o menu")
	expect(not game.intro_active, "e pula a abertura")
	expect(game.current_room_idx == salao and game.completed_missions.has("notebook_configurado") and game.dossies_coletados == 1, "põe o estagiário no andar salvo, com as missões e os pergaminhos")

	# Novo jogo apaga o save
	game._open_title()
	for i in 4:
		await process_frame
	titulo = game.title_screen
	titulo.start_menu()
	var i_novo: int = titulo.menu_items.find("Novo jogo")
	expect(i_novo >= 0, "o menu tem Novo jogo")
	titulo._choose(i_novo)
	expect(not Salvar.existe(), "Novo jogo apaga o save")
	game.queue_free()
	Salvar.apagar()
	Salvar.caminho_atual = Salvar.CAMINHO
	await create_timer(0.3).timeout
	if falhas > 0:
		push_error("CONTINUAR falhou: %d" % falhas)
		quit(1)
		return
	print("CONTINUAR ok")
	quit(0)


func expect(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		push_error("FALHOU: " + msg)
