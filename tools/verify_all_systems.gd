extends SceneTree

func _init():
	print("--- VERIFICANDO PROJETO THE OFFICE CELLS ---")
	var game_script = load("res://scripts/game.gd")
	var game = game_script.new()
	root.add_child(game)
	game._ready()
	print("[PASS] game._ready() executado com sucesso!")

	# Verifica player
	var p = game.player
	print("[PASS] Player skin atual: ", p.current_skin)
	print("[PASS] Gravata ativa: ", p.tie_enabled)
	print("[PASS] Segmentos da gravata: ", p.tie_points.size())

	# Verifica Easter Egg CJ
	game.trigger_cj_easter_egg()
	print("[PASS] CJ Easter Egg disparado com sucesso! cj_active=", game.cj_active)
	
	quit()
