extends SceneTree

const CutsceneScript = preload("res://scripts/loki_ending_cutscene.gd")
const SAMPLES := [2.50, 6.50, 9.80, 11.60, 15.28, 16.80]
const OUTPUT_DIR := "/home/samuel/Documents/Codex/2026-10-25/cha/outputs/loki_full_capture"


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	root.size = Vector2i(1280, 720)
	DirAccess.make_dir_recursive_absolute(OUTPUT_DIR)
	var cutscene: Node2D = CutsceneScript.new()
	root.add_child(cutscene)
	await process_frame
	await process_frame
	cutscene.start_cutscene()
	for sample in SAMPLES:
		cutscene.elapsed = sample
		cutscene.last_take = -1
		cutscene._process(0.0)
		await process_frame
		await process_frame
		await process_frame
		await process_frame
		var image := root.get_texture().get_image()
		if image == null or image.is_empty():
			push_error("LOKI_FULL_CAPTURE: empty window at %.2f" % sample)
			quit(1)
			return
		var path := "%s/t_%05.2f.png" % [OUTPUT_DIR, sample]
		var error := image.save_png(path)
		if error != OK:
			push_error("LOKI_FULL_CAPTURE: save failed %s" % error)
			quit(1)
			return
		print("LOKI_FULL_CAPTURE=", path)
	print("LOKI_FULL_CAPTURE_OK=", SAMPLES.size())
	quit(0)
