extends SceneTree

const Timeline = preload("res://scripts/gta_fire_cameo_timeline.gd")

var failures := 0


func _initialize() -> void:
	var timeline = Timeline.new()

	assert_state(timeline.sample(0.0), "offscreen_audio", -0.18, false, false, false)
	assert_state(timeline.sample(0.5), "entry", -0.18, false, false, false)
	assert_state(timeline.sample(1.0), "crossing", 0.0, false, true, false)
	assert_state(timeline.sample(4.0), "exit", 1.0, true, true, false)
	assert_state(timeline.sample(5.0), "complete", 1.18, false, false, true)

	var large_step = timeline.advance(9.0)
	expect(large_step.just_completed, "large delta must report the completion edge")
	expect(timeline.is_complete(), "large delta must clamp to complete")
	expect(not timeline.advance(1.0).just_completed, "completion edge must fire once")

	timeline.reset()
	expect(is_equal_approx(timeline.elapsed, 0.0), "reset must rewind elapsed time")
	expect(not timeline.is_complete(), "reset must permit replay")
	expect(timeline.advance(5.0).just_completed, "replay must report completion again")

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
