extends SceneTree

const Timeline = preload("res://scripts/gta_fire_cameo_timeline.gd")

var failures := 0


func _initialize() -> void:
	var timeline = Timeline.new()

	assert_state(timeline.sample(0.0), "offscreen_audio", 1.18, false, false, false)
	assert_state(timeline.sample(0.5), "entry", 1.18, true, false, false)
	assert_state(timeline.sample(1.0), "crossing", 1.0, true, true, false)
	assert_state(timeline.sample(3.2), "crossing", 0.5, false, true, false)
	assert_state(timeline.sample(5.4), "exit", 0.0, false, true, false)
	assert_state(timeline.sample(6.4), "offscreen_audio", -0.18, false, true, false)
	assert_state(timeline.sample(10.37), "complete", -0.18, false, false, true)
	var entry_closeup = timeline.sample(1.0).get("closeup_amount")
	var crossing_closeup = timeline.sample(3.2).get("closeup_amount")
	var exit_closeup = timeline.sample(6.4).get("closeup_amount")
	expect(entry_closeup != null and entry_closeup < 0.05, "entry must begin in the wide shot")
	expect(crossing_closeup != null and crossing_closeup > 0.95, "camera must reach a full CJ close-up during the crossing")
	expect(exit_closeup != null and exit_closeup < 0.05, "exit must return to the wide shot")
	var before_letterbox = timeline.sample(0.0).get("letterbox_amount")
	var cinematic_letterbox = timeline.sample(3.2).get("letterbox_amount")
	var complete_letterbox = timeline.sample(10.37).get("letterbox_amount")
	var step_impact = timeline.sample(3.2).get("step_impact")
	expect(before_letterbox != null and is_zero_approx(before_letterbox), "letterbox must be absent before entry")
	expect(cinematic_letterbox != null and cinematic_letterbox >= 0.95, "letterbox must frame the full close shot")
	expect(complete_letterbox != null and is_zero_approx(complete_letterbox), "letterbox must clear on completion")
	expect(step_impact != null and step_impact >= 0.0 and step_impact <= 1.0, "step impact must remain normalized")
	expect(step_impact != null and step_impact > 0.95, "pinned crossing sample must include a cinematic footstep impact")

	# Authored comedy beats: camera notices CJ late, overshoots once, then
	# punctuates a single stumble before holding on the office reaction.
	var unaware = timeline.sample(0.70)
	var catch_up = timeline.sample(1.20)
	var overshoot = timeline.sample(1.70)
	var before_stumble = timeline.sample(2.70)
	var stumble = timeline.sample(3.05)
	var recovery = timeline.sample(3.45)
	var reaction_hold = timeline.sample(6.70)
	var complete = timeline.sample(10.37)

	expect(unaware.get("camera_focus_x") != null and unaware.camera_focus_x < unaware.actor_x - 0.35,
		"camera operator must initially miss CJ instead of anticipating his entrance")
	expect(catch_up.get("camera_focus_x") != null and catch_up.camera_focus_x > catch_up.actor_x,
		"camera catch-up must briefly remain on the entry side of a left-moving CJ")
	expect(overshoot.get("camera_focus_x") != null and overshoot.camera_focus_x < overshoot.actor_x,
		"camera must overshoot past CJ once before settling")
	expect(stumble.get("actor_tilt") != null and absf(stumble.actor_tilt) >= 0.08,
		"stumble must add a readable but bounded root tilt")
	expect(recovery.get("actor_lift") != null and recovery.actor_lift >= 0.06,
		"recovery must include a short airborne hop")
	expect(stumble.get("fire_accent") != null and stumble.fire_accent >= 0.75,
		"fire must flare on the stumble punchline")
	expect(before_stumble.get("fire_accent") != null and before_stumble.fire_accent < 0.45,
		"fire accent must not stay permanently maxed before the stumble")
	expect(stumble.get("camera_impulse") != null and absf(stumble.camera_impulse) >= 0.55,
		"stumble must create one authored camera impulse")
	expect(reaction_hold.get("reaction_hold") != null and reaction_hold.reaction_hold >= 0.95,
		"camera must hold on the office after CJ exits")
	expect(reaction_hold.get("camera_zoom") != null and reaction_hold.camera_zoom <= 0.35,
		"reaction hold must be a restrained office two-shot, not a CJ close-up")
	expect(complete.get("actor_tilt") != null and is_zero_approx(complete.actor_tilt),
		"actor tilt must clear at completion")
	expect(complete.get("actor_lift") != null and is_zero_approx(complete.actor_lift),
		"actor lift must clear at completion")
	expect(complete.get("fire_accent") != null and is_zero_approx(complete.fire_accent),
		"fire accent must clear at completion")
	expect(complete.get("camera_impulse") != null and is_zero_approx(complete.camera_impulse),
		"camera impulse must clear at completion")
	expect(complete.get("pam_reaction") != null and is_zero_approx(complete.pam_reaction),
		"Pam reaction must clear at completion")
	expect(complete.get("erin_reaction") != null and is_zero_approx(complete.erin_reaction),
		"Erin reaction must clear at completion")

	var pam_first = timeline.sample(1.02)
	var erin_delayed = timeline.sample(1.30)
	expect(pam_first.get("pam_reaction") != null and pam_first.pam_reaction >= 0.35,
		"Pam must recoil as CJ enters")
	expect(pam_first.get("erin_reaction") != null and pam_first.erin_reaction <= 0.05,
		"Erin must not react on the same frame as Pam")
	expect(erin_delayed.get("erin_reaction") != null and erin_delayed.erin_reaction >= 0.35,
		"Erin must follow with a delayed double take")

	var motion_samples := [0.50, 0.75, 1.00, 1.70, 2.70, 3.05, 3.25, 3.45, 4.40, 5.40, 6.40]
	var previous_x := INF
	for sample_time in motion_samples:
		var sampled_x: float = timeline.sample(sample_time).actor_x
		expect(sampled_x <= previous_x + 0.0001, "CJ travel must never reverse at %.2f" % sample_time)
		previous_x = sampled_x
	var normal_stride := timeline.sample(2.70).actor_x - timeline.sample(2.90).actor_x
	var stumble_stride := timeline.sample(2.95).actor_x - timeline.sample(3.15).actor_x
	var recovery_stride := timeline.sample(3.30).actor_x - timeline.sample(3.50).actor_x
	expect(stumble_stride < normal_stride * 0.72,
		"stumble must visibly slow horizontal travel without reversing it")
	expect(recovery_stride > stumble_stride * 1.65,
		"recovery must accelerate out of the stumble")

	var large_step = timeline.advance(20.0)
	expect(large_step.just_completed, "large delta must report the completion edge")
	expect(timeline.is_complete(), "large delta must clamp to complete")
	expect(not timeline.advance(1.0).just_completed, "completion edge must fire once")

	timeline.reset()
	expect(is_equal_approx(timeline.elapsed, 0.0), "reset must rewind elapsed time")
	expect(not timeline.is_complete(), "reset must permit replay")
	expect(timeline.advance(10.37).just_completed, "replay must report completion again")

	if failures == 0:
		print("GTA_FIRE_CAMEO_TIMELINE PASS")
		quit(0)
	else:
		push_error("GTA_FIRE_CAMEO_TIMELINE failed: %d assertion(s)" % failures)
		quit(1)


func assert_state(
	state,
	expected_phase: StringName,
	expected_actor_x: float,
	expected_door: bool,
	expected_npc_reaction: bool,
	expected_complete: bool
) -> void:
	expect(state.phase == expected_phase, "phase at %.2f: %s != %s" % [state.time, state.phase, expected_phase])
	expect(is_equal_approx(state.actor_x, expected_actor_x), "actor_x at %.2f: %.3f != %.3f" % [state.time, state.actor_x, expected_actor_x])
	expect(state.door_open == expected_door, "door state at %.2f" % state.time)
	expect(state.npc_reacting == expected_npc_reaction, "NPC reaction at %.2f" % state.time)
	expect(state.complete == expected_complete, "completion at %.2f" % state.time)


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
