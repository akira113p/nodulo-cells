extends SceneTree

const CutsceneScript := preload("res://scripts/loki_ending_cutscene.gd")
const SAMPLES := [1.3, 8.2, 10.9, 18.8, 23.8, 29.9, 43.3, 63.8, 96.8, 124.3, 130.3, 141.8]
const OUTPUT_DIR := "res://artifacts/efetivado_cutscene"


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	root.size = Vector2i(1280, 720)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	var cutscene = CutsceneScript.new()
	root.add_child(cutscene)
	await process_frame
	await process_frame
	cutscene.start_cutscene()
	for sample in SAMPLES:
		cutscene.elapsed = sample
		cutscene.last_take = -1
		cutscene._process(0.0)
		for _frame in range(4):
			await process_frame
		var image := root.get_texture().get_image()
		if image == null or image.is_empty():
			push_error("EFETIVADO_CAPTURE: empty viewport at %.2f" % sample)
			quit(1)
			return
		var path := "%s/t_%06.2f_shot_%02d.png" % [OUTPUT_DIR, sample, cutscene.last_take + 1]
		var error := image.save_png(path)
		if error != OK:
			push_error("EFETIVADO_CAPTURE: could not save %s (%s)" % [path, error])
			quit(1)
			return
		print("EFETIVADO_CAPTURE=", ProjectSettings.globalize_path(path))
	cutscene.stop_cutscene()
	print("EFETIVADO_CAPTURE_OK=", SAMPLES.size())
	quit(0)
