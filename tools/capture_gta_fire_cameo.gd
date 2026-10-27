extends SceneTree

const MAIN_SCENE := preload("res://scenes/main.tscn")
const OUTPUT_DIR := "res://artifacts/gta_fire_cameo_comedy"
const SAMPLES := [
	{"name": "entry", "time": 0.70},
	{"name": "catch_up", "time": 1.20},
	{"name": "stumble", "time": 3.05},
	{"name": "recovery", "time": 3.45},
	{"name": "exit", "time": 5.65},
	{"name": "reaction_hold", "time": 6.70},
]


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	root.size = Vector2i(1280, 720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	var game := MAIN_SCENE.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame

	game.stop_intro_sequence()
	var cameo := game.get_node("GtaFireCameo") as GtaFireCameo
	cameo.set_process(false)
	cameo.reset_event()
	cameo.start_event()

	var previous := 0.0
	for checkpoint in SAMPLES:
		var sample: float = checkpoint.time
		cameo.advance_time(sample - previous)
		previous = sample
		game._process(0.0)
		game.queue_redraw()
		await process_frame
		await process_frame
		await process_frame
		await process_frame
		var image := root.get_texture().get_image()
		if image == null or image.is_empty():
			push_error("GTA_CAMEO_CAPTURE: empty viewport at %.2f" % sample)
			quit(1)
			return
		var path := "%s/%s_%04.2f.png" % [OUTPUT_DIR, checkpoint.name, sample]
		var error := image.save_png(path)
		if error != OK:
			push_error("GTA_CAMEO_CAPTURE: save failed %s" % error)
			quit(1)
			return
		print("GTA_CAMEO_CAPTURE[%s @ %.2fs]=" % [checkpoint.name, sample], ProjectSettings.globalize_path(path))

	var preview_source := "%s/stumble_3.05.png" % OUTPUT_DIR
	var preview_target := "res://artifacts/gta_fire_cameo_preview.png"
	var preview := Image.load_from_file(ProjectSettings.globalize_path(preview_source))
	if preview == null or preview.is_empty() or preview.save_png(preview_target) != OK:
		push_error("GTA_CAMEO_CAPTURE: could not write main preview")
		quit(1)
		return
	print("GTA_CAMEO_CAPTURE_OK=", ProjectSettings.globalize_path(preview_target))
	game.queue_free()
	for _cleanup_frame in range(4):
		await process_frame
	quit(0)
