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
	var cinematic_audio = cutscene.get("cinematic_audio") as AudioStreamPlayer
	expect(cinematic_audio != null, "the storm accent has a dedicated audio player")
	var ch = cutscene.stage.character

	cutscene.seek(4.0)
	expect(cutscene.stage.active_name == "antessala", "4 s: the farewell in front of the Núcleo door (the same room the 2D shows)")
	cutscene.seek(11.6)
	expect(cutscene.stage.active_name == "antessala" and cutscene.stage.active._reader_ok, "11.6 s: he swiped the badge, the reader is green")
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
	cutscene.seek(40.0)
	if cinematic_audio != null:
		expect(cinematic_audio.playing and absf(cinematic_audio.get_playback_position() - 3.1) < 0.35, "40 s: Riser 3 follows the timeline instead of restarting")
		expect(cinematic_audio.volume_db >= -9.0 and cutscene.audio.volume_db <= -7.0, "40 s: the riser leads while the score ducks underneath")
	cutscene.seek(44.0)
	if cinematic_audio != null:
		expect(not cinematic_audio.playing, "after the flash the storm riser is stopped")
	cutscene.seek(60.0)
	expect(cutscene.stage.active_name == "cable" and cutscene.stage.fx.cables[0].visible, "60 s: he holds the first line in the cable void")
	# física: a corda segue a mão dele e balança (Verlet), não é um tubo fixo
	cutscene.seek(60.0)
	for _i in range(20):
		cutscene._update_scene(1.0 / 30.0)
	var rope: Dictionary = cutscene.stage.fx._ropes.get(0, {})
	expect(not rope.is_empty(), "60 s: the held line is simulated as a rope")
	if not rope.is_empty():
		var pts: PackedVector3Array = rope["p"]
		var hand: Vector3 = ch.hand_world("R")
		var nearest := INF
		for q in pts:
			nearest = minf(nearest, q.distance_to(hand))
		expect(nearest < 0.05, "the rope is pinned in his hand (%.3f m)" % nearest)
	# a gravata da camisa branca pende do nó com física
	cutscene.seek(4.0)
	for _i in range(10):
		cutscene._update_scene(1.0 / 30.0)
	var tie: Array = ch._tie_p
	expect(tie.size() == ch.TIE_SEGS + 1 and (tie[0] as Vector3).y - (tie.back() as Vector3).y > 0.3, "the white-shirt tie hangs from the knot")
	# no trono os olhos acendem em verde
	cutscene.seek(129.0)
	expect(ch._eye_mats.size() > 0 and ch._eye_mats[0].emission_energy_multiplier > 1.0, "129 s: his eyes glow green on the throne")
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
