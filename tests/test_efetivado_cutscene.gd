extends SceneTree

const CutsceneScript := preload("res://scripts/efetivado_cutscene.gd")

var failures := 0
var finished_count := 0


func _initialize() -> void:
	var cutscene = CutsceneScript.new()
	root.add_child(cutscene)
	cutscene.cutscene_finished.connect(func() -> void: finished_count += 1)
	await process_frame
	cutscene.start_cutscene()
	expect(cutscene.is_active and not cutscene.in_title, "start_cutscene must open the 3D part")
	expect(cutscene.SHOTS.size() == 31, "the full scene has 31 shots")
	var ch = cutscene.stage.character

	cutscene.seek(4.0)
	expect(cutscene.stage.active_name == "vault", "4 s is the farewell in the dark antechamber")
	cutscene.seek(11.0)
	expect(cutscene.stage.active_name == "control", "11 s is the blue room with the badge reader")
	cutscene.seek(16.0)
	expect(cutscene.stage.active_name == "gold" and is_zero_approx(ch.progress), "16 s: gold storm, still the intern")
	var z_before: float = ch.position.z
	cutscene.seek(20.0)
	expect(ch.position.z > z_before, "he must keep walking forward through the storm")
	cutscene.seek(23.0)
	expect(ch.progress > 0.4 and ch.progress < 0.8, "around 23 s the shirt is half gone")
	cutscene.seek(29.5)
	expect(is_equal_approx(ch.progress, 1.0), "after 28.4 s he wears only the dark suit")
	cutscene.seek(33.5)
	expect(ch.hand_world("L").y > ch.chest_world().y, "at 33.5 s his arms are open above the chest")
	cutscene.seek(60.0)
	expect(cutscene.stage.active_name == "cable" and cutscene.stage.fx.cables[0].visible, "60 s: he holds the first line in the cable void")
	cutscene.seek(126.0)
	expect(cutscene.stage.active_name == "end", "126 s: the throne")
	cutscene.seek(140.0)
	expect(cutscene.stage.active_name == "tree" and not ch.visible, "140 s: the network tree, character off screen")

	cutscene.paused = true
	var frozen: float = cutscene.vt
	cutscene._process(1.0)
	expect(is_equal_approx(cutscene.vt, frozen), "pause must freeze the timeline")
	cutscene.paused = false

	cutscene.seek(146.4)
	cutscene._process(0.2)
	expect(cutscene.in_title, "after 146.5 s the scene becomes the title card")
	cutscene._process(cutscene.TITLE_DURATION + 0.1)
	expect(not cutscene.is_active, "the title card must end the scene")
	expect(finished_count == 1, "cutscene_finished must fire exactly once")
	cutscene.stop_cutscene()
	expect(finished_count == 1, "stopping an inactive scene must not fire again")

	cutscene.queue_free()
	for _frame in range(5):
		await process_frame
	if failures == 0:
		print("EFETIVADO_CUTSCENE PASS")
		quit(0)
	else:
		push_error("EFETIVADO_CUTSCENE failed: %d assertion(s)" % failures)
		quit(1)


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
