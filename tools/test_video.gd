extends SceneTree

func _init():
	print("VideoStreamPlayer: ", ClassDB.class_exists("VideoStreamPlayer"))
	print("VideoStreamTheora: ", ClassDB.class_exists("VideoStreamTheora"))
	quit()
