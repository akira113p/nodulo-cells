extends SceneTree

const CAMEO_SCENE := preload("res://scenes/gta_fire_cameo.tscn")

var failures := 0
var completions := 0
var door_open_events := 0
var npc_active_events := 0


func _initialize() -> void:
	var cameo := CAMEO_SCENE.instantiate()
	root.add_child(cameo)
	await process_frame

	cameo.completed.connect(func(): completions += 1)
	cameo.door_reaction.connect(func(active: bool):
		if active:
			door_open_events += 1
	)
	cameo.npc_reaction.connect(func(active: bool, _intensity: float):
		if active:
			npc_active_events += 1
	)

	cameo.start_event()
	expect(cameo.is_running(), "start_event must activate the cameo")
	cameo.advance_time(1.0)
	expect(is_equal_approx(cameo.actor_normalized_x, 0.0), "actor must reach the left edge at 1 second")
	cameo.advance_time(2.0)
	expect(cameo.actor_normalized_x > 0.6 and cameo.actor_normalized_x < 0.7, "actor must cross left-to-right")
	cameo.advance_time(0.8)
	expect(door_open_events == 1, "door must open exactly once on approach")
	expect(npc_active_events == 1, "NPC reaction must activate exactly once")
	cameo.advance_time(1.2)
	expect(completions == 1, "completion must emit once")
	expect(not cameo.is_running(), "cameo must stop after five seconds")
	cameo.advance_time(3.0)
	expect(completions == 1, "completion must not duplicate after stopping")

	cameo.reset_event()
	expect(not cameo.is_running(), "reset must leave the cameo idle")
	expect(is_equal_approx(cameo.actor_normalized_x, -0.18), "reset must restore off-screen position")
	cameo.start_event()
	cameo.advance_time(5.0)
	expect(completions == 2, "clean replay must complete once more")

	if failures == 0:
		print("GTA_FIRE_CAMEO_BEHAVIOR PASS")
		quit(0)
	else:
		push_error("GTA_FIRE_CAMEO_BEHAVIOR failed: %d assertion(s)" % failures)
		quit(1)


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
