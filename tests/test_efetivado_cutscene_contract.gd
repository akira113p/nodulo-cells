extends SceneTree

const CutsceneScript := preload("res://scripts/loki_ending_cutscene.gd")
const DirectorScript := preload("res://scripts/efetivado_3d_director.gd")

var failures := 0


func _initialize() -> void:
	var cutscene = CutsceneScript.new()
	root.add_child(cutscene)
	await process_frame
	await process_frame

	expect(is_equal_approx(cutscene.TOTAL_DURATION, 143.8), "cutscene must preserve the full REA duration")
	expect(is_zero_approx(cutscene.EPILOGUE_DURATION), "cutscene must not add time beyond the 143.8-second reference")
	expect(cutscene.CUTS.size() == 32, "cutscene must expose 31 exact shots")
	expect(cutscene.three_d_takes.get_script() == DirectorScript, "cutscene must use the new native 31-shot director")
	cutscene.start_cutscene()
	cutscene.elapsed = 20.0
	cutscene._process(0.0)
	expect(cutscene.last_take == 5, "20 seconds must be inside the continuous wardrobe transformation")
	cutscene.elapsed = 138.8
	cutscene._process(0.0)
	expect(cutscene.last_take == 30, "138.8 seconds must render the final network tree shot")
	cutscene.paused = true
	var paused_time: float = cutscene.elapsed
	cutscene._process(1.0)
	expect(is_equal_approx(cutscene.elapsed, paused_time), "pause must freeze the deterministic timeline")
	cutscene.stop_cutscene()
	cutscene.queue_free()
	for _frame in range(20):
		await process_frame

	if failures == 0:
		print("EFETIVADO_CUTSCENE_CONTRACT PASS")
		quit(0)
	else:
		push_error("EFETIVADO_CUTSCENE_CONTRACT failed: %d assertion(s)" % failures)
		quit(1)


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
