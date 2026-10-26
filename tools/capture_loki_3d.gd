extends SceneTree

const TakesScript = preload("res://scripts/scranton_3d_takes.gd")
const CUTS := [0.0, 1.04762, 1.61905, 3.23810, 8.52381, 9.52381, 10.19050, 10.71430, 12.76190, 16.04760, 17.925805]
const SAMPLES := [0.50, 1.30, 2.50, 5.50, 6.50, 8.90, 9.80, 10.40, 11.60, 14.00, 15.28, 16.80]
const OUTPUT_DIR := "/home/samuel/Documents/Codex/2026-10-25/cha/outputs/loki_game_capture"


func _initialize() -> void:
	call_deferred("_capture")


func _capture() -> void:
	DirAccess.make_dir_recursive_absolute(OUTPUT_DIR)
	var takes: SubViewport = TakesScript.new()
	root.add_child(takes)
	await process_frame
	await process_frame
	takes.set_cutscene_active(true)
	for sample in SAMPLES:
		var shot := _shot_for_time(sample)
		var duration: float = CUTS[shot + 1] - CUTS[shot]
		var progress := clampf((sample - CUTS[shot]) / duration, 0.0, 1.0)
		takes.update_shot(shot, progress, sample)
		await process_frame
		await process_frame
		await process_frame
		var image := takes.get_texture().get_image()
		if image == null or image.is_empty():
			push_error("LOKI_CAPTURE: empty viewport at %.2f" % sample)
			quit(1)
			return
		var path := "%s/t_%05.2f_shot_%02d.png" % [OUTPUT_DIR, sample, shot]
		var error := image.save_png(path)
		if error != OK:
			push_error("LOKI_CAPTURE: could not save %s (%s)" % [path, error])
			quit(1)
			return
		print("LOKI_CAPTURE=", path)
	print("LOKI_CAPTURE_OK=", SAMPLES.size())
	quit(0)


func _shot_for_time(time: float) -> int:
	for i in range(CUTS.size() - 1):
		if time >= CUTS[i] and time < CUTS[i + 1]:
			return i
	return CUTS.size() - 2
