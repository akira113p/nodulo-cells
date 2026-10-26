extends SceneTree

func _init():
	var root = Node2D.new()
	var game_script = load("res://scripts/game.gd")
	var game = game_script.new()
	root.add_child(game)
	root_node = root
	print("[OK] Game instantiated successfully in Godot!")
	quit()

var root_node: Node2D
