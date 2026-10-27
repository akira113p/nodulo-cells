extends SceneTree

const Timeline := preload("res://scripts/efetivado_timeline.gd")

var failures := 0


func _initialize() -> void:
	var timeline = Timeline.new()
	expect(is_equal_approx(timeline.DURATION, 143.8), "timeline must preserve the 143.8 second source duration")
	expect(timeline.SOURCE_CUTS.size() == 32, "31 shots require 32 cut boundaries")
	expect(timeline.shot_at(0.0) == 0, "timeline must begin on shot 1")
	expect(timeline.shot_at(3.01) == 1, "shot 2 must begin at source time 5.7")
	expect(timeline.shot_at(143.79) == 30, "timeline must end on shot 31")
	expect(timeline.set_name(9.31) == &"gold", "source time 12.0 must enter the golden set")
	expect(timeline.set_name(40.71) == &"cable", "source time 43.4 must enter the cable set")
	expect(timeline.set_name(128.31) == &"tree", "source time 131.0 must enter the tree set")
	expect(is_zero_approx(timeline.outfit_progress(15.59)), "outfit must still be intern at source time 18.29")
	expect(timeline.outfit_progress(20.0) > 0.4 and timeline.outfit_progress(20.0) < 0.8, "outfit must dissolve continuously mid-transformation")
	expect(is_equal_approx(timeline.outfit_progress(25.7), 1.0), "outfit must be fully transformed at source time 28.4")
	expect(timeline.antenna_progress(26.0) > 0.2 and timeline.antenna_progress(26.0) < 1.0, "antennas must grow instead of appearing instantly")
	timeline.advance(timeline.DURATION)
	expect(timeline.is_complete(), "timeline must complete at the exact source duration")

	if failures == 0:
		print("EFETIVADO_TIMELINE PASS")
		quit(0)
	else:
		push_error("EFETIVADO_TIMELINE failed: %d assertion(s)" % failures)
		quit(1)


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
